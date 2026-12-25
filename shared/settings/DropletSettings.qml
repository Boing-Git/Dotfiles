import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings, as droplet/Settings.qml keeps them in
// ~/.local/state/droplet/settings.json (Droplet watches it: a change shows at once): its edge
// and circles. The desktop widgets are every shell's (Settings app → Widgets). What every shell shares (Do not disturb, the AI, the music
// stretch…) is on the All shells page (CommonSettings.qml).
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/droplet/settings.json"

    property var saved: ({})
    property string error: ""
    signal failed(string text)

    readonly property var items: [
        { id: "edge", group: "Droplet", label: "Edge", help: "The edge of the screen the drop comes out of. On the top edge, its middle stays the AI's.", type: "choice",
          value: ["left", "right", "top", "bottom"].indexOf(saved.edge) >= 0 ? saved.edge : "right", default: "right",
          options: ["left", "right", "top", "bottom"], optionLabels: ["Left", "Right", "Top", "Bottom"] },
        { id: "design", group: "Droplet", label: "Design", help: "Material: M3 Expressive, flat and frosted. Liquid Glass: the drops, their necks, the sliders and the cards are one body of clear glass that bends what's behind it, with a lit rim. Game mode turns it off.", type: "choice",
          value: choice(saved.design, ["material", "glass"], "material"), default: "material", options: ["material", "glass"], optionLabels: ["Material", "Liquid Glass"] },
        { id: "circleColors", group: "Droplet", label: "Circle colours", help: "The circles on offer: all one colour, or by kind (a group secondary, a task tertiary). Surface: a quiet surface colour. The chain you've joined stays primary.", type: "choice",
          value: choice(saved.circleColors, ["kind", "primary", "secondary", "tertiary", "surface"], "secondary"), default: "secondary",
          options: ["kind", "primary", "secondary", "tertiary", "surface"], optionLabels: ["By kind", "Primary", "Secondary", "Tertiary", "Surface"],
          swatches: [["secondary_container", "tertiary_container"], ["primary_container"], ["secondary_container"], ["tertiary_container"], ["surface_container_highest"]] },
        { id: "circleShape", group: "Droplet", label: "Circle shape", help: "Circles, or M3E shapes: each circle wears a soft shape of its own from M3E's library (cookies, clovers, a flower…), always the same one for the same circle. Pictures stay rounded squares.", type: "choice",
          value: choice(saved.circleShape, ["circle", "m3e"], "circle"), default: "circle", options: ["circle", "m3e"], optionLabels: ["Circles", "M3E shapes"] },
        { id: "frost", group: "Droplet", label: "Frost", help: "How see-through the circles on offer, their names and the sliders' tracks are (the volume and brightness OSDs' too), with the desktop frosted behind them. 0: opaque. The chain you've joined and the OSDs' drops are always opaque, and everything is in game mode. In Liquid Glass only the names are frosted by this.", type: "number",
          value: typeof saved.frost === "number" ? saved.frost : 0.3, default: 0.3, min: 0, max: 0.6, step: 0.05, decimals: 2 },
    ]
    function choice(v, options, fallback) { return options.indexOf(v) >= 0 ? v : fallback }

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
