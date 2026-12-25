pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings, kept in ~/.local/state/droplet/settings.json (the Settings app's Droplet
// page writes them). What every shell shares comes from there: Screen time (`dotfiles screentime
// on | off`), the screen AI's model, and the rest in Shared.qml (Settings app → All shells).
Singleton {
    id: root

    readonly property bool assistant: Shared.assistant     // the AI: pull a drop down out of the top edge (Super + A)
    readonly property bool mascot: Shared.mascot           // Droplet's mascot, hiding in plain sight
    property bool screenTime: true  // the Screen time circle, and the tracking itself
    readonly property bool automations: Shared.automations // the Automations circle (scripts/parts/automate.py)
    property bool screenAiClaude: false // screenpilot's model: Claude, or the local one (shared by every shell)
    readonly property bool dnd: Shared.dnd                 // Do not disturb: a new notification doesn't come out (an urgent one still does)

    // how far the loudest music stretches the Media circle (a share of its radius; 0: it doesn't)
    readonly property real musicStretch: Shared.musicStretch
    // how see-through the circles on offer are, Hyprland blurring the desktop behind them
    // (hypr/modules/winrules.lua: the "droplet" layer); 0: solid. The chain stays solid (the
    // accent), and so is everything in game mode, where Hyprland doesn't blur
    property real frost: 0.3
    readonly property real glass: GameMode.on ? 1 : 1 - frost
    function frosted(c) { return Qt.rgba(c.r, c.g, c.b, c.a * glass) }
    // the design: "material" (M3 Expressive: flat, frosted), or "glass": Liquid Glass (Glass.qml), its
    // colour (0 clear), how blurred what's behind it is, and how far its rim bends it
    property string design: "material"
    readonly property var designs: ["material", "glass"]
    readonly property bool liquid: design === "glass" && !GameMode.on && !GameMode.lowSpec
    property real glassTint: 0.35
    property real glassFrost: 0.35
    property real glassBend: 0.6
    // the circles' colours: by "kind" (a group secondary, a task tertiary), or all one: "primary",
    // "secondary", "tertiary", or a quiet "surface" (as Dial-E's Ring colours)
    property string circleColors: "secondary"
    readonly property var circleColorses: ["kind", "primary", "secondary", "tertiary", "surface"]
    // the circles' shape: "circle", or "m3e": each its own soft shape from M3E's library (Bubble.qml)
    property string circleShape: "circle"
    readonly property var circleShapes: ["circle", "m3e"]

    // the edge of the screen the drop comes out of (Settings → Edge, or the Settings app)
    property string edge: "right"
    readonly property var edges: ["left", "right", "top", "bottom"]
    function setEdge(e) {
        if (edges.indexOf(e) < 0 || e === edge) return
        edge = e
        _write()
    }

    function toggle(key) {
        if (["assistant", "mascot", "automations", "dnd"].indexOf(key) >= 0) { Shared.set(key, !root[key]); return }
        root[key] = !root[key]
        if (key === "screenTime") Quickshell.execDetached([screenTimeScript, "screentime", root.screenTime ? "on" : "off"])
        else if (key === "screenAiClaude") Quickshell.execDetached(["screenpilot", "backend", root.screenAiClaude ? "claude" : "local"])
        else _write()
    }

    readonly property string screenTimeScript: Quickshell.shellDir + "/../scripts/dotfiles"
    readonly property string path: Quickshell.env("HOME") + "/.local/state/droplet/settings.json"

    // (watched: what the Settings app changes takes effect at once)
    FileView {
        path: root.path
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const o = JSON.parse(text())
                if (root.edges.indexOf(o.edge) >= 0) root.edge = o.edge
                if (typeof o.frost === "number" && o.frost >= 0 && o.frost <= 0.6) root.frost = o.frost
                if (root.designs.indexOf(o.design) >= 0) root.design = o.design
                for (const k of ["glassTint", "glassFrost", "glassBend"])
                    if (typeof o[k] === "number" && o[k] >= 0 && o[k] <= 1) root[k] = o[k]
                if (root.circleColorses.indexOf(o.circleColors) >= 0) root.circleColors = o.circleColors
                if (root.circleShapes.indexOf(o.circleShape) >= 0) root.circleShape = o.circleShape
            } catch (e) { /* none yet, or broken: the defaults */ }
        }
    }
    Process {
        running: true
        command: [root.screenTimeScript, "screentime", "status"]
        stdout: StdioCollector { onStreamFinished: root.screenTime = text.trim() !== "off" }
    }
    Process {
        running: true
        command: ["screenpilot", "backend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.screenAiClaude = text.trim() === "claude" }
    }

    // to a temp file first, then renamed over the real one
    Process { id: writer }
    function _write() {
        writer.exec(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1.tmp" && mv "$1.tmp" "$1"',
                     "sh", root.path, JSON.stringify({ edge: root.edge, frost: root.frost, circleColors: root.circleColors, circleShape: root.circleShape,
                         design: root.design, glassTint: root.glassTint, glassFrost: root.glassFrost, glassBend: root.glassBend }, null, 2)])
    }
}
