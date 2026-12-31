pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Applies a setting the cheapest way that still takes effect, instead of restarting the shell
// for every change. Nothing here is a per-variable list, the decision is derived at runtime:
//
//   Quickshell variable exposed as a property of Vars  -> live: set on Vars right away
//                                                         (components bind to Vars, so they update)
//   Quickshell variable Vars does not expose           -> nothing binds to it live, so the shell
//                                                         reloads in place to pick it up
//   Hyprland variable                                  -> `hyprctl reload`, the shell keeps running
//
// Every change is also persisted through the omniformis CLI. Writes are debounced and sent as a
// single ordered batch, so dragging a slider doesn't spawn a process per pixel.
QtObject {
    id: root

    property int debounceMs: 250

    // Quickshell variables that are live in Vars (no shell reload needed) but that Hyprland's own
    // Lua config *also* reads straight out of quickshell/theme/variables.js — e.g. deco.lua's
    // isFramed() check on panelStyle (zeroes window rounding in "Framed" style) and animations.lua's
    // pillPosition check (picks the slide direction). Without this, those keys looked fully live
    // from the Quickshell side and never got a `hyprctl reload`, so Hyprland's half stayed stale
    // until something else happened to trigger one. Add a key here whenever a new Hyprland Lua
    // module starts reading variables.js for it.
    property var hyprDependentKeys: ({ "panelStyle": true, "pillPosition": true })

    // "<source>:<key>" -> { source, key, value, needsShell }; the latest value per key wins
    property var _pending: ({})

    // ── changes made elsewhere ── (the shared Settings app, `omniformis qs set`, the AI): Puffy's
    // variables.js is read again when it changes, and each value that changed in it is taken
    // live, as a change from this shell's own Settings is; one Vars can't take live reloads the
    // shell in place. Only values that differ from the file's last read are taken (Vars works
    // some out from others, which a blanket re-apply would undo), and none this shell is still
    // writing (the file is behind those)
    property var _fileValues: null
    property FileView _file: FileView {
        // beside this file, not the shell's: Droplet and Dial-E run it too, for the desktop widgets
        path: Qt.resolvedUrl("../theme/variables.js").toString().replace(/^file:\/\//, "")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root._takeOver(text())
    }
    function _takeOver(text) {
        var now = {};
        var re = /^\s*var\s+(\w+)\s*=\s*(.+?);\s*$/gm;
        var m;
        while ((m = re.exec(text)) !== null)
            now[m[1]] = m[2];
        var before = root._fileValues;
        root._fileValues = now;
        if (before === null)
            return;
        var reloadShell = false;
        for (var key in now) {
            if (before[key] === now[key] || root._pending["qs:" + key] !== undefined)
                continue;
            if (!isLive(key)) {
                reloadShell = true;
                continue;
            }
            try {
                Vars.setLive(key, _typed(key, JSON.parse(now[key])));
            } catch (e) {
                console.warn("SettingsApply: couldn't take " + key + " = " + now[key] + " from variables.js: " + e);
            }
        }
        if (!reloadShell)
            return;

        // (while this shell is still writing, the reload waits for its last write)
        if (writer.running)
            writer.reloadShell = true;
        else
            Quickshell.reload(false);
    }

    function _source(source) {
        var s = String(source || "").toLowerCase();
        return (s === "qs" || s === "quickshell") ? "qs" : "hypr";
    }

    // A Quickshell variable is live when the running shell exposes it on Vars.
    function isLive(key) {
        var value;
        try {
            value = Vars[key];
        } catch (e) {
            return false;
        }
        if (typeof value === "function")
            return false;
        if (value !== undefined)
            return true;
        // A property that currently holds undefined still exists on the object
        try {
            return key in Vars;
        } catch (e) {
            return false;
        }
    }

    // Coerce to the type the live property already has, so "1" stays a string for a string property
    // and "true" becomes a real boolean for a bool one.
    function _typed(key, value) {
        var current = Vars[key];
        switch (typeof current) {
        case "boolean":
            return value === true || String(value) === "true";
        case "number":
            var n = Number(value);
            return isNaN(n) ? current : n;
        case "string":
            return String(value);
        default:
            if (typeof value === "string") {
                try { return JSON.parse(value); } catch (e) {}
            }
            return value;
        }
    }

    // source: "qs" | "quickshell" | "hypr" (anything else counts as Hyprland)
    function set(source, key, value) {
        var src = _source(source);
        var live = false;
        if (src === "qs" && isLive(key)) {
            try {
                Vars.setLive(key, _typed(key, value));
                live = true;
            } catch (e) {
                console.warn("SettingsApply: live update of " + key + " failed: " + e);
            }
        }
        var pending = root._pending;
        pending[src + ":" + key] = {
            source: src,
            key: key,
            value: String(value),
            needsShell: src === "qs" && !live,
            needsHypr: src === "qs" && !!root.hyprDependentKeys[key]
        };
        root._pending = pending;
        flushTimer.restart();
    }

    function flush() {
        // one batch at a time: the next waits for this one's writes
        if (writer.running) {
            flushTimer.restart();
            return;
        }
        var args = [];
        var needsShell = false;
        var needsHypr = false;
        for (var id in root._pending) {
            var p = root._pending[id];
            args.push(p.source, p.key, p.value);
            needsShell = needsShell || p.needsShell;
            needsHypr = needsHypr || p.source === "hypr" || p.needsHypr;
        }
        root._pending = ({});
        if (args.length === 0)
            return;

        var script = 'hypr="$1"; shift; ' +
            'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; ' +
            'while [ "$#" -ge 3 ]; do "$bin" "$1" set "$2" "$3" >/dev/null 2>&1; shift 3; done; ' +
            '[ "$hypr" = yes ] && hyprctl reload >/dev/null 2>&1; true';
        writer.reloadShell = needsShell;
        writer.command = ["bash", "-c", script, "omniformis-apply", (needsHypr || needsShell) ? "yes" : "no"].concat(args);
        writer.running = true;
    }

    // A setting the running shell can't take live is read by a reload in place once it's
    // written: the same process, so nothing is killed and relaunched
    property Process writer: Process {
        property bool reloadShell: false
        onExited: if (reloadShell) Quickshell.reload(false)
    }

    property Timer flushTimer: Timer {
        interval: root.debounceMs
        repeat: false
        onTriggered: root.flush()
    }
}
