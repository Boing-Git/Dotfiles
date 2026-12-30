import QtQuick
import Quickshell
import Quickshell.Io
import "schema.js" as S

// An app's settings in its own config file (schema.js APPS: WezTerm, cava, btop, fastfetch,
// Starship): read whenever the file changes, and written back one value at a time, only that
// value's characters, in one atomic write once the value has rested 300 ms.
Item {
    id: src
    property string app
    readonly property var info: S.APPS[app]
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"

    property var items: []
    property string error: ""
    property var _pending: ({})
    signal failed(string text)
    signal wrote()

    function set(id, value) {
        const now = Object.assign(S.goesWith(app, id, value, k => (items.find(i => i.id === k) || {}).value), { [id]: value })
        items = items.map(it => it.id in now ? Object.assign({}, it, { value: now[it.id] }) : it)
        const p = Object.assign({}, _pending, now)
        _pending = p
        settle.restart()
    }
    Timer {
        id: settle
        interval: 120
        onTriggered: {
            let text = file.text()
            for (const id in src._pending) {
                const out = S.writeSetting(text, S.appSetting(src.app, id), src._pending[id])
                if (out === null) { src.failed("Couldn't find where " + id + " goes in " + src.info.file); continue }
                text = out
            }
            src._pending = ({})
            if (text === file.text()) return
            if (src.dry) { console.info("settings (dry): would write " + src.info.file); return }
            file.setText(text)
        }
    }

    FileView {
        id: file
        path: src.dotfiles + "/" + src.info.file
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onLoaded: { src.items = S.appItems(src.app, text()).map(it => it.id in src._pending ? Object.assign({}, it, { value: src._pending[it.id] }) : it); src.error = "" }
        onFileChanged: reload()
        onLoadFailed: src.error = "Can't read " + src.info.file
        onSaved: { if (src.info.after) Quickshell.execDetached(src.info.after); src.wrote() }
        onSaveFailed: err => src.failed("Couldn't write " + src.info.file + " (error " + err + ")")
    }
}
