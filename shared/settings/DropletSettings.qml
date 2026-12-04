import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings, as droplet/Settings.qml keeps them: four in
// ~/.local/state/droplet/settings.json (Droplet watches it: a change shows at once). What every
// shell shares is on the All shells page (CommonSettings.qml).
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/droplet/settings.json"

    property var saved: ({})
    property string error: ""
    signal failed(string text)

    readonly property var items: [
        { id: "assistant", group: "Droplet", label: "Ask the AI", help: "Pull a drop down out of the top edge (Super + A).", type: "bool", value: saved.assistant !== false, default: true },
        { id: "mascot", group: "Droplet", label: "Mascot", help: "Droplet's mascot, hiding in plain sight.", type: "bool", value: saved.mascot !== false, default: true },
        { id: "automations", group: "Droplet", label: "Automations", help: "The Automations circle.", type: "bool", value: saved.automations !== false, default: true },
        { id: "edge", group: "Droplet", label: "Edge", help: "The edge of the screen the drop comes out of. On the top edge, its middle stays the AI's.", type: "choice",
          value: ["left", "right", "top", "bottom"].indexOf(saved.edge) >= 0 ? saved.edge : "right", default: "right",
          options: ["left", "right", "top", "bottom"], optionLabels: ["Left", "Right", "Top", "Bottom"] },
    ]

    function set(id, value) {
        const o = Object.assign({}, saved)
        o[id] = value
        saved = o
        if (dry) { console.info("settings (dry): would write " + path); return }
        file.setText(JSON.stringify(o, null, 2) + "\n")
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
}
