import QtQuick
import Quickshell
import Quickshell.Io

// Droplet's settings, as droplet/Settings.qml keeps them in
// ~/.local/state/droplet/settings.json (Droplet watches it: a change shows at once): its
// switches, its edge and its clock on the desktop. What every shell shares is on the All shells
// page (CommonSettings.qml).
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
        { id: "dnd", group: "Droplet", label: "Do not disturb", help: "A new notification doesn't come out of the edge (an urgent one still does); it waits in Control center → Notifications.", type: "bool", value: saved.dnd === true, default: false },
        { id: "edge", group: "Droplet", label: "Edge", help: "The edge of the screen the drop comes out of. On the top edge, its middle stays the AI's.", type: "choice",
          value: ["left", "right", "top", "bottom"].indexOf(saved.edge) >= 0 ? saved.edge : "right", default: "right",
          options: ["left", "right", "top", "bottom"], optionLabels: ["Left", "Right", "Top", "Bottom"] },
        // the clock on the desktop (droplet/Clock.qml): there while any of these is on
        { id: "clockTime", group: "Clock", label: "Time", help: "The clock floating on the desktop (drag it anywhere): hands, or the hours over the minutes. With seconds, a dot runs round its rim.", type: "choice",
          value: choice(saved.clockTime, ["off", "hands", "hands-s", "24", "24s", "12", "12s"], "hands"), default: "hands",
          options: ["off", "hands", "hands-s", "24", "24s", "12", "12s"],
          optionLabels: ["Off", "Hands", "Hands, seconds", "24-hour", "24-hour, seconds", "12-hour", "12-hour, seconds"] },
        { id: "clockWeekday", group: "Clock", label: "Day of the week", help: "Round the inside of the clock's rim.", type: "choice",
          value: choice(saved.clockWeekday, ["off", "short", "full"], "short"), default: "short",
          options: ["off", "short", "full"], optionLabels: ["Off", "Mon", "Monday"] },
        { id: "clockDate", group: "Clock", label: "Date", help: "Round the inside of the clock's rim, after the day (Numbers: as your locale writes it).", type: "choice",
          value: choice(saved.clockDate, ["off", "day", "short", "long", "numbers"], "day"), default: "day",
          options: ["off", "day", "short", "long", "numbers"], optionLabels: ["Off", "7", "7 Dec", "7 December", "Numbers"] },
        { id: "clockWeek", group: "Clock", label: "Week number", help: "The week of the year (Week 50), across the rim from the date.", type: "bool", value: saved.clockWeek === true, default: false },
        { id: "clockPlace", group: "Clock", label: "Where", help: "On the desktop (under the windows), or with the circles: there only while they're out, over everything.", type: "choice",
          value: choice(saved.clockPlace, ["desktop", "circles"], "desktop"), default: "desktop", options: ["desktop", "circles"], optionLabels: ["Desktop", "With the circles"] },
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
