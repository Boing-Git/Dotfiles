import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings, as droplet/Settings.qml keeps them: three in
// ~/.local/state/droplet/settings.json (Droplet reads it when it starts), and two that every
// shell shares: Screen time (scripts/screentime.py on | off) and the screen AI's model
// (screenpilot backend claude | local).
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/droplet/settings.json"

    property var saved: ({})
    property bool screenTime: true
    property bool claude: false
    property string error: ""
    signal failed(string text)

    readonly property var items: [
        { id: "assistant", group: "Droplet", label: "Ask the AI", help: "Pull a drop down out of the top edge (Super + A).", type: "bool", value: saved.assistant !== false, default: true },
        { id: "mascot", group: "Droplet", label: "Mascot", help: "Droplet's mascot, hiding in plain sight.", type: "bool", value: saved.mascot !== false, default: true },
        { id: "automations", group: "Droplet", label: "Automations", help: "The Automations circle.", type: "bool", value: saved.automations !== false, default: true },
        { id: "screenTime", group: "Every shell", label: "Screen time", help: "The Screen time circle, and the tracking itself.", type: "bool", value: screenTime },
        { id: "claude", group: "Every shell", label: "Screen AI uses Claude", help: "Off: the local model.", type: "bool", value: claude }
    ]

    function set(id, value) {
        if (id === "screenTime") { screenTime = value; run([dotfiles + "/scripts/screentime.py", value ? "on" : "off"]); return }
        if (id === "claude") { claude = value; run(["screenpilot", "backend", value ? "claude" : "local"]); return }
        const o = Object.assign({}, saved)
        o[id] = value
        saved = o
        if (dry) { console.info("settings (dry): would write " + path); return }
        file.setText(JSON.stringify(o, null, 2) + "\n")
    }
    function run(args) {
        if (dry) { console.info("settings (dry): " + JSON.stringify(args)); return }
        setter.command = args
        setter.running = true
    }

    FileView {
        id: file
        path: src.path
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onLoaded: { try { src.saved = JSON.parse(text()) } catch (e) { src.saved = ({}) } }
        onFileChanged: reload()
        onSaveFailed: err => src.failed("Couldn't write Droplet's settings (error " + err + ")")
    }
    Process {
        running: true
        command: [src.dotfiles + "/scripts/screentime.py", "status"]
        stdout: StdioCollector { onStreamFinished: src.screenTime = text.trim() !== "off" }
    }
    Process {
        running: true
        command: ["screenpilot", "backend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) src.claude = text.trim() === "claude" }
    }
    Process {
        id: setter
        stderr: StdioCollector { id: err }
        onExited: code => { if (code !== 0) src.failed(err.text.trim().split("\n")[0] || "That didn't take") }
    }
}
