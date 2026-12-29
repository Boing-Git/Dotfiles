pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "curves.js" as C

// The shells' own motion: each shell's motion.js (quickshell/, puffy/theme/, droplet/, spotlight/), all in
// the one format curves.js reads (readMotion), so every shell is read, shown and written the
// same way. Edits stay here until Apply, which rewrites that one file in one atomic write,
// numbers only; the shell reloads to use them (each reads its file once at start), so it's
// one deliberate step, not every slider tick. A file not in the format is left alone (the
// page says why).
Singleton {
    id: shells

    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    // MOTION_SHELLS_DIR: read and write a copy of the shells' folders instead (tests)
    readonly property string root: Quickshell.env("MOTION_SHELLS_DIR") || dotfiles

    property int revision: 0
    property string running: ""        // the shell running now (scripts/shell current)
    // the shells being reworked: marked so here, and still switched to (for working on them)
    readonly property var rework: []
    property string status: ""
    property string statusKind: ""
    function setStatus(kind, text) { statusKind = kind; status = text }
    function clone(v) { return JSON.parse(JSON.stringify(v)) }

    // per shell: { tokens: [{ id, section, kind, group, help }], values (as edited here),
    // saved (as the file has them), error, users: { id: [files] } (null until the files are searched) }
    property var _st: ({})
    function _of(shell) {
        if (!_st[shell]) _st[shell] = { tokens: [], values: null, saved: null, error: "", users: null }
        return _st[shell]
    }

    function info(shell) { return C.shellInfo(shell) }
    function tokens(shell) { revision; return _of(shell).tokens }
    function error(shell) { revision; return _of(shell).error }
    function ready(shell) { revision; return !!_of(shell).values }
    function users(shell, id) { revision; const u = _of(shell).users; return u ? u[id] || [] : null }
    function dirty(shell) {
        revision
        const s = _of(shell)
        return !!s.values && JSON.stringify(s.values) !== JSON.stringify(s.saved)
    }

    // which: "" as edited, "saved" as the file has it, "orig" the original it's compared with
    function value(shell, id, which) {
        revision
        const s = _of(shell)
        if (which === "orig") {
            const o = info(shell).originals[id]
            return o !== undefined ? o : s.saved ? s.saved[id] : null
        }
        const src = which === "saved" ? s.saved : s.values
        return src && src[id] !== undefined ? src[id] : null
    }
    // the edited values of a shell, { id: value } (for its scene)
    function valuesOf(shell) { revision; return _of(shell).values || ({}) }

    function set(shell, id, v) {
        const s = _of(shell)
        if (!s.values || s.values[id] === undefined) return
        s.values[id] = v
        revision++
    }
    function reset(shell, id) { const o = value(shell, id, "orig"); if (o !== null) set(shell, id, clone(o)) }
    function resetAll(shell) {
        const s = _of(shell)
        if (!s.values) return
        for (const t of s.tokens) { const o = info(shell).originals[t.id]; if (o !== undefined) s.values[t.id] = clone(o) }
        revision++
    }
    function revert(shell) { const s = _of(shell); if (s.saved) { s.values = clone(s.saved); revision++ } }

    function apply(shell) {
        const s = _of(shell), f = fileOf(shell)
        if (!s.values || !f) return
        const out = C.writeMotion(f.text(), s.values)
        if (out === null) { setStatus("error", info(shell).file + " changed shape: not written"); return }
        if (dry && !Quickshell.env("MOTION_SHELLS_DIR")) { console.info("motion (dry): would write " + info(shell).file); return }
        f.setText(out)
    }

    function _read(shell, text) {
        const s = _of(shell), r = C.readMotion(text)
        if (!r) {
            s.error = info(shell).name + "'s " + info(shell).file + " isn't in the motion format, so it's left alone"
            revision++
            return
        }
        const keep = dirty(shell)
        s.error = ""
        s.tokens = r.tokens
        // edits not applied yet stay; otherwise follow the file
        if (!s.values || !keep) s.values = clone(r.values)
        s.saved = r.values
        revision++
        usersSoon.restart()
    }
    function _failed(shell) { _of(shell).error = "Can't read " + info(shell).file; revision++ }

    function _wrote(shell) { setStatus("ok", "Applied to " + info(shell).name + ": it reloads with them") }
    function _writeFailed(shell, err) { setStatus("error", "Couldn't write " + info(shell).file + " (error " + err + ")") }

    // one file each (an inline component can't see `shells`, so four plain ones)
    FileView {
        id: dialFile
        path: shells.root + "/" + C.shellInfo("dial-e").file
        watchChanges: true; atomicWrites: true; printErrors: false
        onLoaded: shells._read("dial-e", text())
        onFileChanged: reload()
        onLoadFailed: shells._failed("dial-e")
        onSaved: shells._wrote("dial-e")
        onSaveFailed: err => shells._writeFailed("dial-e", err)
    }
    FileView {
        id: puffyFile
        path: shells.root + "/" + C.shellInfo("puffy").file
        watchChanges: true; atomicWrites: true; printErrors: false
        onLoaded: shells._read("puffy", text())
        onFileChanged: reload()
        onLoadFailed: shells._failed("puffy")
        onSaved: shells._wrote("puffy")
        onSaveFailed: err => shells._writeFailed("puffy", err)
    }
    FileView {
        id: dropletFile
        path: shells.root + "/" + C.shellInfo("droplet").file
        watchChanges: true; atomicWrites: true; printErrors: false
        onLoaded: shells._read("droplet", text())
        onFileChanged: reload()
        onLoadFailed: shells._failed("droplet")
        onSaved: shells._wrote("droplet")
        onSaveFailed: err => shells._writeFailed("droplet", err)
    }
    FileView {
        id: spotlightFile
        path: shells.root + "/" + C.shellInfo("spotlight").file
        watchChanges: true; atomicWrites: true; printErrors: false
        onLoaded: shells._read("spotlight", text())
        onFileChanged: reload()
        onLoadFailed: shells._failed("spotlight")
        onSaved: shells._wrote("spotlight")
        onSaveFailed: err => shells._writeFailed("spotlight", err)
    }
    function fileOf(shell) { return shell === "dial-e" ? dialFile : shell === "puffy" ? puffyFile : shell === "droplet" ? dropletFile : shell === "spotlight" ? spotlightFile : null }

    // who reads each value: one grep per shell over its QML for the names the value goes by
    // (the command is made when it runs: the tokens are plain objects, not something to bind to)
    Timer {
        id: usersSoon
        interval: 300
        onTriggered: {
            if (usersProc.running) { restart(); return }
            const args = ["sh", "-c", 'cd "$1" && shift && while [ $# -gt 0 ]; do grep -rnoE "$3" "$2" --include=*.qml --exclude-dir=greeter | sed "s|^|$1	|"; shift 3; done; true', "sh", shells.root]
            for (const sh of C.SHELLS) {
                const ids = shells._of(sh.id).tokens.map(t => t.id)
                if (ids.length) args.push(sh.id, sh.folder, C.grepPattern(sh.id, ids))
            }
            usersProc.command = args
            usersProc.running = true
        }
    }
    Process {
        id: usersProc
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = {}
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab > 0) (lines[line.slice(0, tab)] = lines[line.slice(0, tab)] || []).push(line.slice(tab + 1))
                }
                for (const sh of C.SHELLS) {
                    const s = shells._of(sh.id)
                    s.users = C.usersFrom((lines[sh.id] || []).join("\n"), sh.id, s.tokens.map(t => t.id))
                }
                shells.revision++
            }
        }
    }

    // ── which shell runs ──
    Process {
        id: currentProc
        command: [shells.dotfiles + "/scripts/shell", "current"]
        stdout: StdioCollector { onStreamFinished: shells.running = text.trim() }
    }
    function look() { if (currentProc.running) looksoon.restart(); else currentProc.running = true }
    // switched somewhere else (a shell's own list, a terminal): the page follows. The choice is written just before
    // the old shell stops, so a moment later
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-shell"
        printErrors: false
        watchChanges: true
        onFileChanged: { reload(); looksoon.restart() }
    }
    Timer { id: looksoon; interval: 900; onTriggered: shells.look() }

    Component.onCompleted: currentProc.running = true
}
