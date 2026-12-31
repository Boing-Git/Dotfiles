import QtQuick
import Quickshell
import Quickshell.Io

// Settings read and written through a command: omniformis (Hyprland's, Puffy's) or a shell's own
// IPC (Dial-E's). `listArgs` prints them as JSON, parse(json) turns that into SettingsList items,
// setArgs(id, value) is the command that writes one. A change shows at once and is sent once the
// value has rested 400 ms (so a dragged slider sends only where it stops), one command at a time;
// then the list is read again, so the page shows what was really kept.
Item {
    id: src
    property var listArgs: []
    property var parse: null
    property var setArgs: null
    // an answer on stdout that means it didn't take (Dial-E's IPC answers "Error: …")
    property string failPrefix: "Error"
    property string unavailable: "Couldn't read these settings"
    property bool dry: Quickshell.env("MOTION_DRY") === "1"

    property var items: []
    property string error: ""
    property bool loading: false
    property var _pending: ({})

    // asked to read while a read ran: that one may have the old values, so it is read once more
    property bool again: false
    signal failed(string text)

    function refresh() {
        if (lister.running) { again = true; return }
        again = false
        loading = true
        lister.command = listArgs
        lister.running = true
    }
    function set(id, value) {
        items = items.map(it => it.id === id ? Object.assign({}, it, { value: value }) : it)
        const p = Object.assign({}, _pending)
        p[id] = value
        _pending = p
        settle.restart()
    }
    function text(v) { return typeof v === "boolean" ? (v ? "true" : "false") : String(v) }

    Timer { id: settle; interval: 150; onTriggered: src._next() }
    function _next() {
        if (setter.running) return
        const ids = Object.keys(_pending)
        if (!ids.length) { refresh(); return }
        const id = ids[0], value = _pending[id], p = Object.assign({}, _pending)
        delete p[id]
        _pending = p
        if (dry) { console.info("settings (dry): " + JSON.stringify(setArgs(id, text(value)))); _next(); return }
        setter.command = setArgs(id, text(value))
        setter.running = true
    }

    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                // (what's still being changed keeps its new value: read back, a slider in mid-drag would jump)
                try { src.items = src.parse(JSON.parse(text)).map(it => it.id in src._pending ? Object.assign({}, it, { value: src._pending[it.id] }) : it); src.error = "" }
                catch (e) { src.error = src.unavailable }
                src.loading = false
            }
        }
        onExited: code => { if (code !== 0) { src.error = src.unavailable; src.loading = false } if (src.again) src.refresh() }
    }
    Process {
        id: setter
        stdout: StdioCollector { id: setOut }
        stderr: StdioCollector { id: setErr }
        onExited: code => {
            const said = (setErr.text || setOut.text || "").trim()
            if (code !== 0 || said.indexOf(src.failPrefix) === 0) src.failed(said.split("\n")[0] || "That didn't take")
            src._next()
        }
    }
    Component.onCompleted: refresh()
}
