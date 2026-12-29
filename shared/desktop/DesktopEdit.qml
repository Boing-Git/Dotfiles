pragma Singleton
import QtQuick
import Quickshell
import "../theme"

// Edit mode for the desktop: the wallpaper shrinks (desktop/DesktopStage.qml draws it, over the windows), the
// widgets shrink with it, wiggle and can be moved and resized; only there (desktop/Widgets/WidgetFrame.qml).
Singleton {
    id: root

    property bool wanted: false      // asked for: the stage gets the wallpaper ready
    property bool on: false          // it is on, or on its way
    readonly property bool raised: on || go > 0   // the desktop is over the windows
    property real go: 0              // 0 the desktop as it is, 1 shrunk
    property string tab: ""          // the panel beside it: "" none, "widgets", "wallpaper", "style"
    property string shownTab: ""     // (it keeps showing the last one as it leaves)
    onTabChanged: if (tab !== "") shownTab = tab
    property real side: tab !== "" ? 1 : 0        // and it makes room for the panel
    Behavior on side {
        id: siding
        enabled: root.raised && !Vars.reduceMotion
        SequentialAnimation {
            PauseAnimation { duration: siding.targetValue === 0 ? Vars.panelEmpties : 0 }
            NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
        }
    }
    readonly property real scale: 1 - (0.22 + 0.075 * side) * go
    // of the screen's width and height: left of the panel, under the toolbar
    readonly property real shift: -0.1 * side * go
    readonly property real drop: (0.02 + 0.0127 * side) * go

    function start(at) {
        if (wanted || Vars.gameMode) return
        past = []
        future = []
        tab = at || ""
        wanted = true
        late.restart()
    }
    // opens it at a page of the panel beside it; at that page already, ends it
    function toggle(at) { if (!wanted) start(at); else if (tab === at) done(); else tab = at }
    // (the wallpaper is there: now)
    function ready() { if (wanted && !on) { late.stop(); on = true; Sounds.play("open"); move.to = 1; move.restart() } }
    function done() {
        if (!wanted) return
        late.stop()
        if (on) Sounds.play("close")
        wanted = on = false
        move.to = 0
        move.restart()
    }
    Timer { id: late; interval: 800; onTriggered: root.ready() }
    NumberAnimation {
        id: move
        target: root
        property: "go"
        duration: Vars.reduceMotion ? 0 : 380
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Vars.customStandard
        onFinished: if (!root.on) root.tab = ""
    }

    // ── moves snap to this many px (0: anywhere) ──
    property int grid: 0

    // ── undo ── what changed, each { key, from, to }: a widget's place { x, y, size }, or "var:" and a setting
    property var past: []
    property var future: []
    function did(key, from, to) {
        if (JSON.stringify(from) === JSON.stringify(to)) return
        past = past.concat([{ key: key, from: from, to: to }])
        future = []
    }
    function undo() { if (past.length) { const e = past[past.length - 1]; past = past.slice(0, -1); future = future.concat([e]); put(e.key, e.from) } }
    function redo() { if (future.length) { const e = future[future.length - 1]; future = future.slice(0, -1); past = past.concat([e]); put(e.key, e.to) } }
    signal placed(string key, var spot)       // a widget goes there
    function put(key, value) { if (key.startsWith("var:")) write(key.slice(4), value); else place(key, value) }
    // (a widget that isn't there yet, a preset is only just switching it on, takes its place as it comes)
    property var waiting: ({})
    function place(key, spot) { waiting[key] = spot; placed(key, spot) }
    function take(key) { const s = waiting[key]; delete waiting[key]; return s }

    // ── the settings ── one of Puffy's variables (Settings → Widgets has the same)
    function set(name, value) { did("var:" + name, Vars[name], value); write(name, value) }
    function write(name, value) { Quickshell.execDetached([Looks.scripts + "dotfiles", "qs", "set", name, String(value)]) }

    // ── every widget: its name in Settings → Widgets, and what switches it ──
    readonly property var widgets: [
        { name: "Desktop icons", icon: "apps", key: "desktopIconsEnabled" }, { name: "Clock", icon: "schedule", key: "desktopClockEnabled" },
        { name: "Calendar", icon: "calendar_month", key: "desktopCalenderEnabled" }, { name: "Media player", icon: "music_note", key: "desktopMediaPlayerEnabled" },
        { name: "Music visualizer", icon: "graphic_eq", key: "desktopAudioVisualizerEnabled" }, { name: "System vitals", icon: "memory", key: "desktopSystemVitalsEnabled" },
        { name: "Weather", icon: "partly_cloudy_day", key: "desktopWeatherEnabled" }, { name: "To-do list", icon: "checklist", key: "desktopTodoEnabled" },
        { name: "Water", icon: "water_drop", key: "desktopWaterEnabled" },
        { name: "Batteries", icon: "battery_full", key: "desktopBatteryEnabled" }]

    // where each widget is, for a preset (`omniformis preset` asks for it: DesktopWidgets.qml); and back
    property var spots: ({})          // (WidgetFrame.qml keeps it: key → { x, y, size })
    function note(key, spot) { const s = Object.assign({}, spots); s[key] = spot; spots = s }
    function lay(layout) { for (const k in layout) place(k, layout[k]) }

    // the desktop's menu, asked for by a widget (DesktopWidgets.qml opens it): `page` one of DesktopMenu's
    signal asked(var screen, real x, real y, string widget, string page)

    // the Settings app at one widget
    function settings(widget) {
        done()
        Quickshell.execDetached([Looks.scripts + "settings", "widgets/settings/" + widget])
    }
}
