import QtQuick
import Quickshell
import Quickshell.Io

// Guide's settings (shared/guide), kept in ~/.local/state/dotfiles-guide/settings.json: the
// Settings app's Guide page writes them and an open Guide follows at once. Beside them, what
// you've opened there (seen.json: { feature: day }), which picks its "Try these".
Item {
    id: src
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string folder: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-guide"

    property var saved: ({})
    property var seen: ({})
    // the files have been read, or aren't there: what's above is what counts
    property bool ready: false
    property string error: ""
    signal failed(string text)
    // a row that opens another page of Settings
    signal go(string where)

    readonly property var items: [
        { id: "shells", group: "What it shows", label: "Features of", help: "Every shell's features, or only what works in the one that runs.", type: "choice",
          value: saved.shells === "running" ? "running" : "all", default: "all", options: ["all", "running"], optionLabels: ["All shells", "The running one"] },
        { id: "pictures", group: "What it shows", label: "Pictures", help: "A screenshot with each feature that has one. Low-spec mode turns them off.", type: "bool", value: saved.pictures !== false, default: true },
        { id: "ai", group: "What it shows", label: "Ask the AI from Guide", help: "A question goes to the local AI with what Guide found on it; nothing leaves this computer. It's off too while All shells → Ask the AI is.", type: "bool", value: saved.ai !== false, default: true },
        { id: "count", group: "Try these", label: "Remember what I've opened", help: "Guide's home suggests features you haven't opened yet.", type: "bool", value: saved.count !== false, default: true },
        { id: "forget", group: "Try these", label: "Forget what I've opened", help: opened ? opened + (opened === 1 ? " feature" : " features") + " opened so far." : "Nothing opened yet.", type: "link" },
        { id: "login", group: "Opening it", label: "Open at the next login", help: "Once: it turns itself off when Guide has opened.", type: "bool", value: saved.login === true, default: false },
        { id: "shortcut", group: "Opening it", label: "Its shortcut", help: "On the Shortcuts page, with every other.", type: "link" }
    ]
    readonly property int opened: Object.keys(seen).length
    function value(id) { return items.find(i => i.id === id).value }

    function set(id, value) {
        if (id === "shortcut") { go("shortcuts/settings/Open the guide"); return }
        if (id === "forget") { write(seenFile, src.seen = ({})); return }
        const o = Object.assign({}, saved)
        o[id] = value
        write(file, saved = o)
    }
    // it opened by itself at the login: once is enough, and the first start (`start`, from
    // scripts/install) comes only once too, whether you go through it or close it
    function openedAtLogin() { write(file, saved = Object.assign({}, saved, { login: false, start: false })) }
    // a feature was opened in Guide
    function mark(id) {
        if (!value("count") || seen[id]) return
        const o = Object.assign({}, seen)
        o[id] = Qt.formatDate(new Date(), "yyyy-MM-dd")
        write(seenFile, seen = o)
    }
    function write(view, value) {
        if (dry) { console.info("settings (dry): would write " + view.path); return }
        view.setText(JSON.stringify(value, null, 2) + "\n")
    }
    function parse(text) { try { return JSON.parse(text) } catch (e) { return {} } }

    FileView {
        id: file
        path: src.folder + "/settings.json"
        atomicWrites: true
        watchChanges: true
        printErrors: false
        blockLoading: true          // (a few bytes, and Guide's first page needs them)
        onLoaded: src.saved = src.parse(text())
        onFileChanged: reload()
        onSaveFailed: err => src.failed("Couldn't write Guide's settings (error " + err + ")")
    }
    FileView {
        id: seenFile
        path: src.folder + "/seen.json"
        atomicWrites: true
        watchChanges: true
        printErrors: false
        blockLoading: true
        onLoaded: src.seen = src.parse(text())
        onFileChanged: reload()
        onSaveFailed: err => src.failed("Couldn't write what you've opened (error " + err + ")")
    }
    Component.onCompleted: { file.text(); seenFile.text(); ready = true }
}
