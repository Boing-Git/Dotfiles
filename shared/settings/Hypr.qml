pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "curves.js" as C

// Hyprland's animations as one document: curves (bezier and spring), each leaf's own values
// (a leaf without any takes its parent's), and the animation options.
//
// Read from the style Hyprland uses now (extract.lua runs hypr/modules/animations.lua with a
// stand-in `hl`). Every change is applied live with `hyprctl eval`, and once Hyprland has
// taken it, saved as the Custom style (hypr/modules/animations/Custom.lua, written
// atomically) with AnimateStyle set to custom through omniformis (which puts the old value
// back if Hyprland refuses it). Only what Hyprland accepted is ever saved; the Custom.lua a
// session first replaces is kept in ~/.local/state/dotfiles-motion (the last ten).
//
//   MOTION_HYPR_DIR=<copy of hypr/>  read and save there instead (tests)
//   MOTION_DRY=1                     send nothing to Hyprland or omniformis (logged instead)
Singleton {
    id: hypr

    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property string hyprDir: Quickshell.env("MOTION_HYPR_DIR") || dotfiles + "/hypr"
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string customFile: hyprDir + "/modules/animations/Custom.lua"
    readonly property string backupDir: Quickshell.env("MOTION_HYPR_DIR") ? Quickshell.env("MOTION_HYPR_DIR") + "/../motion-backups"
        : (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-motion"

    // ── the document ── (changed only through change(), which bumps revision: bind to it)
    property var doc: ({ curves: {}, leaves: {}, options: {} })
    property int revision: 0
    property bool ready: false
    property string loadError: ""

    property string activeModule: ""   // the style file Hyprland loads now, e.g. "slipStream"
    property string styleSetting: ""   // AnimateStyle in variables.lua
    property bool gameMode: false      // Game mode turns Hyprland's animations off
    property bool vert: false          // Puffy's pill is on a side: the style's workspaces slide vertically
    property var styles: []            // style files to start from
    property string startedFrom: ""    // the style this document was started from
    property bool custom: false        // the document is the Custom style (saved or about to be)

    // selection
    property string leaf: "windowsIn"
    property string curve: "default"

    property var undoStack: []
    property string status: ""
    property string statusKind: ""      // "ok", "busy", "error", "note"
    property bool liveOk: true

    function setStatus(kind, text) { statusKind = kind; status = text }

    // ── reading ──
    function effective(name) { revision; return C.effective(doc, name) }
    function curveOf(name) { revision; return C.curveOf(doc, name) }
    function curveNames() { revision; return Object.keys(doc.curves).concat(Object.keys(C.BUILTIN_CURVES).filter(n => !doc.curves[n])) }
    function own(name) { revision; return !!doc.leaves[name] }

    function select(name) {
        if (!C.LEAF[name]) return
        leaf = name
        const e = C.effective(doc, name)
        if (C.curveOf(doc, e.curve)) curve = e.curve
    }

    // ── changing ── `key` groups a gesture's changes into one undo step
    property string _lastKey: ""
    property real _lastAt: 0
    function change(key, fn) {
        const now = Date.now()
        if (key !== _lastKey || now - _lastAt > 1200)
            undoStack = undoStack.concat([JSON.stringify(doc)]).slice(-100)
        _lastKey = key
        _lastAt = now
        fn(doc)
        custom = true
        revision++
        apply()
    }

    function undo() {
        if (undoStack.length === 0) return
        doc = JSON.parse(undoStack[undoStack.length - 1])
        undoStack = undoStack.slice(0, -1)
        _lastKey = ""
        custom = true
        revision++
        if (!C.curveOf(doc, curve)) curve = C.effective(doc, leaf).curve
        apply()
    }

    // a leaf takes values of its own (a copy of what it inherited), or goes back to inheriting
    function setOwn(name, yes) {
        change("own:" + name, d => {
            if (!yes) { delete d.leaves[name]; return }
            const e = C.effective(d, name)
            d.leaves[name] = { enabled: e.enabled, speed: e.speed, curve: e.curve,
                               style: C.styleValid(name, e.style) ? e.style : "" }
        })
    }

    function setLeaf(name, field, value) {
        change(field + ":" + name, d => {
            if (!d.leaves[name]) {
                const e = C.effective(d, name)
                d.leaves[name] = { enabled: e.enabled, speed: e.speed, curve: e.curve, style: C.styleValid(name, e.style) ? e.style : "" }
            }
            d.leaves[name][field] = value
            if (field === "enabled" && value && !C.curveOf(d, d.leaves[name].curve)) d.leaves[name].curve = "default"
        })
        if (field === "curve") curve = value
    }

    function setCurve(name, value) { change("curve:" + name, d => { d.curves[name] = value }) }

    // a new curve (a copy of the selected one when it's the same type), given to `forLeaf`
    function newCurve(type, forLeaf) {
        let name = ""
        change("new", d => {
            name = C.freeName(d, type)
            const from = C.curveOf(d, curve)
            d.curves[name] = type === "spring"
                ? (from && from.type === "spring" ? { type: "spring", mass: from.mass, stiffness: from.stiffness, damping: from.damping }
                                                  : { type: "spring", mass: 1, stiffness: 238.12, damping: 24.21 })
                : (from && from.type === "bezier" ? { type: "bezier", p: from.p.slice() } : { type: "bezier", p: [0.2, 0, 0, 1] })
            if (forLeaf) {
                if (!d.leaves[forLeaf]) {
                    const e = C.effective(d, forLeaf)
                    d.leaves[forLeaf] = { enabled: true, speed: e.speed, curve: name, style: C.styleValid(forLeaf, e.style) ? e.style : "" }
                }
                d.leaves[forLeaf].enabled = true
                d.leaves[forLeaf].curve = name
            }
        })
        curve = name
    }

    // false when the name is taken or not allowed
    function renameCurve(from, to) {
        if (to === from) return true
        if (!C.validName(to) || doc.curves[to] || C.BUILTIN_CURVES[to] || !doc.curves[from]) return false
        change("rename", d => {
            const curves = {}
            for (const n in d.curves) curves[n === from ? to : n] = d.curves[n]
            d.curves = curves
            for (const l in d.leaves) if (d.leaves[l].curve === from) d.leaves[l].curve = to
        })
        curve = to
        return true
    }

    // only a curve nothing uses any more (a switched-off leaf that kept it falls back to default)
    function deleteCurve(name) {
        if (!doc.curves[name] || C.usersOf(doc, name).length > 0) return
        change("delete", d => {
            delete d.curves[name]
            for (const l in d.leaves) if (d.leaves[l].curve === name) d.leaves[l].curve = "default"
        })
        curve = C.effective(doc, leaf).curve
    }

    function setOption(key, value) { change("option:" + key, d => { d.options[key] = value }) }
    function option(key) { revision; return !!doc.options[key] }

    // ── starting from a style file ──
    function startFrom(style) {
        if (!ready || presetProc.running) return
        presetProc.style = style
        presetProc.command = ["lua", Quickshell.shellDir + "/extract.lua", hyprDir, style]
        presetProc.running = true
    }

    Process {
        id: presetProc
        property string style: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let x = null
                try { x = JSON.parse(text) } catch (e) {}
                if (!x) { hypr.setStatus("error", "Couldn't read the " + presetProc.style + " style"); return }
                const fresh = C.fromExtract(x)
                hypr.change("preset", d => { d.curves = fresh.curves; d.leaves = fresh.leaves; d.options = fresh.options })
                hypr.startedFrom = presetProc.style
                hypr.select(hypr.leaf)
            }
        }
    }

    // ── live: the whole document, every leaf set to what it ends up with ──
    property string _pending: ""
    function apply() {
        const p = C.problems(doc)
        if (p.length > 0) { liveOk = false; setStatus("error", p[0]); return }
        const text = C.lua(doc, true, vert)
        if (evalProc.running) { _pending = text; return }
        _eval(text)
    }

    function _eval(text) {
        if (dry) { console.info("motion (dry): hyprctl eval, " + text.length + " characters"); _evaluated("ok"); return }
        evalProc.command = ["hyprctl", "eval", text]
        evalProc.running = true
    }

    function _evaluated(answer) {
        if (answer === "ok") {
            liveOk = true
            setStatus("busy", "Applied · saving")
            saveTimer.restart()
        } else {
            liveOk = false
            setStatus("error", "Hyprland said: " + (answer || "nothing (is it running?)"))
        }
    }

    Process {
        id: evalProc
        stdout: StdioCollector { onStreamFinished: if (hypr._pending === "") hypr._evaluated(text.trim()) }
    }
    // the newest change waiting for the one before it to land (a slider drag sends many)
    Timer {
        interval: 30
        repeat: true
        running: hypr._pending !== ""
        onTriggered: if (!evalProc.running) { const t = hypr._pending; hypr._pending = ""; hypr._eval(t) }
    }

    // ── saving: after Hyprland took the change, once the hand rests ──
    Timer { id: saveTimer; interval: 700; onTriggered: hypr.save() }
    property bool _backedUp: false
    function save() {
        if (!custom || !liveOk) return
        if (evalProc.running || _pending !== "") { saveTimer.restart(); return }
        const text = C.lua(doc, false)
        if (!_backedUp) {
            _backedUp = true
            backupProc.text = text
            backupProc.running = true
            return
        }
        _write(text)
    }

    Process {
        id: backupProc
        property string text: ""
        command: ["sh", "-c", 'mkdir -p "$1" && if [ -f "$2" ]; then cp "$2" "$1/Custom-$(date +%Y%m%d-%H%M%S).lua"; fi; '
            + 'ls -1t "$1"/Custom-*.lua 2>/dev/null | tail -n +11 | xargs -r rm -f --', "sh", hypr.backupDir, hypr.customFile]
        onExited: hypr._write(backupProc.text)
    }

    function _write(text) {
        if (dry && !Quickshell.env("MOTION_HYPR_DIR")) { console.info("motion (dry): would save Custom.lua, " + text.length + " characters"); _saved(); return }
        customView.setText(text)
    }

    FileView {
        id: customView
        path: hypr.customFile
        atomicWrites: true
        printErrors: false
        onSaved: hypr._saved()
        onSaveFailed: err => hypr.setStatus("error", "Couldn't save " + hypr.customFile + " (error " + err + ")")
    }
    function _saved() {
        if (styleSetting.toLowerCase() === "custom") { setStatus("ok", "Saved as your Custom style"); return }
        setStatus("busy", "Saved · switching Hyprland to it")
        if (dry) { console.info("motion (dry): omniformis hypr set AnimateStyle custom"); _styleSet(0, ""); return }
        styleProc.running = true
    }

    Process {
        id: styleProc
        command: ["sh", "-c", 'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; exec "$bin" hypr set AnimateStyle custom']
        stderr: StdioCollector { id: styleErr }
        onExited: code => hypr._styleSet(code, styleErr.text)
    }
    function _styleSet(code, err) {
        if (code === 0) {
            styleSetting = "custom"
            activeModule = "Custom"
            setStatus("ok", "Saved · Hyprland now uses your Custom style")
        } else {
            setStatus("error", "Saved, but AnimateStyle didn't change: " + (String(err).trim().split("\n")[0] || "omniformis failed"))
        }
    }

    // ── loading what Hyprland uses now ──
    Process {
        id: listProc
        command: ["lua", Quickshell.shellDir + "/extract.lua", hypr.hyprDir, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text).styles
                    hypr.styles = all.filter(s => !/Vert$/.test(s) && s !== "Custom")
                    hypr._allStyles = all
                } catch (e) {}
            }
        }
        // then what's in use (Game mode needs the list to find its style's file)
        onExited: activeProc.running = true
    }
    property var _allStyles: []

    Process {
        id: activeProc
        command: ["lua", Quickshell.shellDir + "/extract.lua", hypr.hyprDir, "active"]
        stdout: StdioCollector { onStreamFinished: hypr._loaded(text) }
        onExited: code => { if (code !== 0 && !hypr.ready) hypr.loadError = "Couldn't read Hyprland's styles (extract.lua needs lua)" }
    }
    // Game mode: animations.lua stops before it loads a style, so the style is read by name
    Process {
        id: namedProc
        stdout: StdioCollector { onStreamFinished: hypr._loaded(text) }
    }

    // the first read only: after it, the document is yours
    function _loaded(text) {
        if (ready) return
        let x = null
        try { x = JSON.parse(text) } catch (e) {}
        if (!x) { loadError = "Couldn't read Hyprland's styles (extract.lua needs lua)"; return }
        // the read of animations.lua as Hyprland runs it says what's in use
        if (!_retried) {
            styleSetting = x.style || ""
            gameMode = !!x.gameMode
            vert = x.vertical === true
        }
        const mod = x.loaded && x.loaded.length ? x.loaded[x.loaded.length - 1] : ""
        // Game mode stops animations.lua before it loads a style, and the vertical variant is the
        // style with its workspace slides turned: either way, read the style file itself by name
        if (!_retried && (!mod || vert)) {
            _retried = true
            const want = styleSetting.toLowerCase() === "springy" ? "spring" : styleSetting.toLowerCase()
            const hit = mod || _allStyles.find(s => s.toLowerCase() === want)
            if (hit) { namedProc.command = ["lua", Quickshell.shellDir + "/extract.lua", hyprDir, hit]; namedProc.running = true; return }
        }
        const loadedFrom = mod || styleSetting
        activeModule = loadedFrom
        doc = C.fromExtract(x)
        custom = loadedFrom === "Custom"
        startedFrom = custom ? "" : loadedFrom
        revision++
        ready = true
        select(leaf)
        if (x.problems && x.problems.length) setStatus("note", "Read with a problem: " + x.problems[0])
        else if (gameMode) setStatus("note", "Game mode is on: Hyprland's animations stay off until you turn it off")
    }
    property bool _retried: false

    Component.onCompleted: listProc.running = true

    // ── trying a leaf on the desktop ── each try is one detached script that puts everything
    // back itself, so closing the editor mid-try can't leave the screen zoomed or elsewhere
    signal testWindow(int ms)
    signal testLayer(int ms)

    function tryKind(name) {
        if (/^(global|windows|windowsIn|windowsOut|fade|fadeIn|fadeOut)$/.test(name)) return "window"
        if (name === "windowsMove") return "move"
        if (/^(fadeSwitch|fadeShadow|fadeGlow|fadeDim|border|borderangle|shadowangle|glowangle)$/.test(name)) return "focus"
        if (/^specialWorkspace/.test(name)) return "special"
        if (/^(layers|fadeLayers)/.test(name)) return "layer"
        if (/^workspaces/.test(name)) return "workspace"
        if (name === "zoomFactor") return "zoom"
        return ""
    }

    function _detached(script, args) {
        if (dry) { console.info("motion (dry): " + script + "  " + JSON.stringify(args)); return }
        Quickshell.execDetached(["sh", "-c", script, "sh"].concat(args))
    }

    readonly property string testTitle: "Motion test"
    function tryOn(name) {
        const k = tryKind(name)
        const win = 'window = "title:^(' + testTitle + ')$"'
        if (k === "window") testWindow(1400)
        else if (k === "layer") testLayer(1400)
        else if (k === "move") {
            testWindow(2200)
            _detached('sleep 0.6; hyprctl eval "$1" >/dev/null; sleep 0.8; hyprctl eval "$2" >/dev/null',
                ["hl.dispatch(hl.dsp.window.move({ x = 180, y = 0, relative = true, " + win + " }))",
                 "hl.dispatch(hl.dsp.window.move({ x = -180, y = 0, relative = true, " + win + " }))"])
        } else if (k === "focus") {
            // the test window opens, then the focus goes back to this app: both borders change
            testWindow(1900)
            _detached('sleep 0.8; hyprctl eval "$1" >/dev/null', ['hl.dispatch(hl.dsp.focus({ window = "class:^(dotfiles\\\\.settings)$" }))'])
        } else if (k === "special") {
            testWindow(3300)
            _detached('sleep 0.5; hyprctl eval "$1" >/dev/null; sleep 0.25; hyprctl eval "$2" >/dev/null; sleep 1.2; hyprctl eval "$2" >/dev/null',
                ['hl.dispatch(hl.dsp.window.move({ workspace = "special:motion", follow = false, ' + win + " }))",
                 'hl.dispatch(hl.dsp.workspace.toggle_special("motion"))'])
        } else if (k === "workspace") {
            _detached('ws=$(hyprctl -j activeworkspace | jq -r .id) || exit 1; hyprctl eval "$1" >/dev/null; sleep 1; '
                + 'hyprctl eval "$(printf \'hl.dispatch(hl.dsp.focus({ workspace = "%s" }))\' "$ws")" >/dev/null',
                ['hl.dispatch(hl.dsp.focus({ workspace = "emptynm" }))'])
        } else if (k === "zoom") {
            _detached('z=$(hyprctl -j getoption cursor:zoom_factor | jq -r .float) || exit 1; hyprctl eval "$1" >/dev/null; sleep 1.2; '
                + 'hyprctl eval "hl.config({ cursor = { zoom_factor = $z } })" >/dev/null',
                ["hl.config({ cursor = { zoom_factor = 1.8 } })"])
        }
    }
}
