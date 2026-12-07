pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings: an on / off per feature, kept in ~/.local/state/droplet/settings.json
// (Tree.qml shows them as the Settings circle, each a task that flips it). Screen time is the
// one switch every shell shares (scripts/screentime.py on | off), so it is read from there.
Singleton {
    id: root

    property bool assistant: true   // the AI: pull a drop down out of the top edge (Super + A)
    property bool mascot: true      // Droplet's mascot, hiding in plain sight
    property bool screenTime: true  // the Screen time circle, and the tracking itself
    property bool automations: true // the Automations circle (scripts/automate/automate.py)
    property bool screenAiClaude: false // screenpilot's model: Claude, or the local one (shared by every shell)
    property bool dnd: false         // Do not disturb: a new notification doesn't come out (an urgent one still does)

    // the edge of the screen the drop comes out of (Settings → Edge, or the Settings app)
    property string edge: "right"
    readonly property var edges: ["left", "right", "top", "bottom"]
    function setEdge(e) {
        if (edges.indexOf(e) < 0 || e === edge) return
        edge = e
        _write()
    }

    // ── the clock on the desktop ── (Clock.qml) each of what it shows is off, or says it its own
    // way; it is there while any of them is on. Where it floats: shares of the screen (dragged)
    property string clockTime: "hands"      // "hands", "24", "12" (digits); with "-s" / "s" a seconds dot; "off"
    property string clockWeekday: "short"   // "short" (Sun), "full" (Sunday), "off"
    property string clockDate: "day"        // "day" (7), "short" (7 Dec), "long" (7 December), "numbers", "off"
    property bool clockWeek: false          // the week of the year (Week 49)
    property string clockPlace: "desktop"   // "desktop": on the desktop, under the windows; "circles": with the circles, while they're out
    property real clockX: 0.16
    property real clockY: 0.22
    readonly property bool clockShown: clockTime !== "off" || clockWeekday !== "off" || clockDate !== "off" || clockWeek
    readonly property var clockTimes: ["hands", "hands-s", "24", "24s", "12", "12s", "off"]
    readonly property var clockWeekdays: ["short", "full", "off"]
    readonly property var clockDates: ["day", "short", "long", "numbers", "off"]
    readonly property var clockPlaces: ["desktop", "circles"]
    function placeClock(x, y) {
        clockX = Math.max(0, Math.min(1, x))
        clockY = Math.max(0, Math.min(1, y))
        _write()
    }

    // what the Settings circle lists
    readonly property var all: [
        { key: "assistant", label: "Ask the AI", icon: "auto_awesome" },
        { key: "mascot", label: "Mascot", icon: "water_drop" },
        { key: "screenTime", label: "Screen time", icon: "hourglass_top" },
        { key: "automations", label: "Automations", icon: "bolt" },
        { key: "screenAiClaude", label: "Screen AI: Claude", icon: "cloud" }
    ]

    function toggle(key) {
        root[key] = !root[key]
        if (key === "screenTime") Quickshell.execDetached([screenTimeScript, root.screenTime ? "on" : "off"])
        else if (key === "screenAiClaude") Quickshell.execDetached(["screenpilot", "backend", root.screenAiClaude ? "claude" : "local"])
        else _write()
    }

    readonly property string screenTimeScript: Quickshell.shellDir + "/../scripts/screentime.py"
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
                if (typeof o.assistant === "boolean") root.assistant = o.assistant
                if (typeof o.mascot === "boolean") root.mascot = o.mascot
                if (typeof o.automations === "boolean") root.automations = o.automations
                if (typeof o.dnd === "boolean") root.dnd = o.dnd
                if (root.edges.indexOf(o.edge) >= 0) root.edge = o.edge
                if (root.clockTimes.indexOf(o.clockTime) >= 0) root.clockTime = o.clockTime
                if (root.clockWeekdays.indexOf(o.clockWeekday) >= 0) root.clockWeekday = o.clockWeekday
                if (root.clockDates.indexOf(o.clockDate) >= 0) root.clockDate = o.clockDate
                if (typeof o.clockWeek === "boolean") root.clockWeek = o.clockWeek
                if (root.clockPlaces.indexOf(o.clockPlace) >= 0) root.clockPlace = o.clockPlace
                if (typeof o.clockX === "number" && o.clockX >= 0 && o.clockX <= 1) root.clockX = o.clockX
                if (typeof o.clockY === "number" && o.clockY >= 0 && o.clockY <= 1) root.clockY = o.clockY
            } catch (e) { /* none yet, or broken: the defaults */ }
        }
    }
    Process {
        running: true
        command: [root.screenTimeScript, "status"]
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
                     "sh", root.path, JSON.stringify({ assistant: root.assistant, mascot: root.mascot, automations: root.automations, dnd: root.dnd, edge: root.edge,
                         clockTime: root.clockTime, clockWeekday: root.clockWeekday, clockDate: root.clockDate, clockWeek: root.clockWeek, clockPlace: root.clockPlace,
                         clockX: root.clockX, clockY: root.clockY }, null, 2)])
    }
}
