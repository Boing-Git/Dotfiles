import QtQuick
import Quickshell
import Quickshell.Io

// Spotlight's settings, as spotlight/Settings.qml keeps them in ~/.local/state/spotlight/settings.json
// (Spotlight watches it: a change shows at once): its edge, where the bar rests, how it turns, the handle and the
// wallpapers. What every shell shares is on the All shells page (CommonSettings.qml).
Item {
    id: src
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/spotlight/settings.json"

    property var saved: ({})
    property string error: ""
    signal failed(string text)

    readonly property real place: typeof saved.place === "number" ? saved.place : 0.16
    readonly property var items: [
        { id: "edge", pic: "bar", look: place, group: "Spotlight", label: "Edge", help: "The edge of the screen the bar comes from, rests near and goes back to. Its handle is there too.", type: "choice",
          value: ["top", "bottom", "left", "right"].indexOf(saved.edge) >= 0 ? saved.edge : "top", default: "top",
          options: ["top", "bottom", "left", "right"], optionLabels: ["Top", "Bottom", "Left", "Right"] },
        { id: "place", group: "Spotlight", label: "Distance", help: "How far from its edge the bar rests, as a share of the screen's height.", percent: true, type: "number",
          value: place, default: 0.16, min: 0.04, max: 0.5, step: 0.02, decimals: 2 },
        { id: "turn", group: "Spotlight", label: "Turn", help: "How far each piece turns as it comes and goes, in degrees. 0: they come straight in. Reduce motion (All shells) fades them in where they are.", type: "number",
          value: typeof saved.turn === "number" ? saved.turn : 30, default: 30, min: 0, max: 60, step: 5, decimals: 0 },
        { id: "handle", group: "Spotlight", label: "Handle", help: "A small handle in the middle of that edge: point at it and click to open the bar with the mouse. The shortcuts work without it.", type: "bool",
          value: saved.handle !== false, default: true },
        { id: "liveWallpaper", group: "Spotlight", label: "Wallpapers as you scroll", help: "Going from one wallpaper to the next puts it up at once, and the colours follow when you stop. Off: scrolling only shows it, and Enter or a click puts it up.", type: "bool",
          value: saved.liveWallpaper === true, default: false },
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
        onLoaded: { try { src.saved = JSON.parse(text()) || ({}) } catch (e) { src.saved = ({}) } }
        onFileChanged: reload()
        onSaveFailed: err => src.failed("Couldn't write Spotlight's settings (error " + err + ")")
    }
}
