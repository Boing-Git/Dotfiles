pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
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

    // ── room ── how much of the other widgets (those that are on) this box would lie on, px²
    function others(key) {
        const on = {}, at = key.split("@")[1]
        for (const w of widgets) on[w.name] = !!Vars[w.key]
        return Object.keys(spots).filter(k => k !== key && k.split("@")[1] === at && on[k.split("@")[0]]).map(k => spots[k])
    }
    function lap(x, y, w, h, s) { return Math.max(0, Math.min(x + w, s.x + s.w * s.size) - Math.max(x, s.x)) * Math.max(0, Math.min(y + h, s.y + s.h * s.size) - Math.max(y, s.y)) }
    function over(key, x, y, w, h) { return others(key).reduce((sum, s) => sum + lap(x, y, w, h, s), 0) }
    // the place nearest to x, y where it lies on none of them, or on as little as can be
    function free(key, x, y, w, h) {
        const all = others(key), screen = Quickshell.screens.find(s => s.name === key.split("@")[1])
        if (!screen) return Qt.point(x, y)
        const maxX = Math.max(0, screen.width - w), maxY = Math.max(0, screen.height - h)
        let best = Qt.point(Math.min(x, maxX), Math.min(y, maxY)), least = Infinity
        const look = (a, b) => {
            // (a gap round it counts too, but less than going far)
            const cost = all.reduce((sum, s) => sum + lap(a, b, w, h, s) * 100 + (lap(a - 12, b - 12, w + 24, h + 24, s) > 0 ? 40 : 0), 0) + Math.hypot(a - x, b - y)
            if (cost < least) { least = cost; best = Qt.point(a, b) }
        }
        look(best.x, best.y)
        for (let a = 0; ; a = Math.min(maxX, a + 24)) {
            for (let b = 0; ; b = Math.min(maxY, b + 24)) { look(a, b); if (b >= maxY) break }
            if (a >= maxX) break
        }
        return best
    }
    // one that is switched on finds a free place, if it would land on others. (Not as the shell starts: then they
    // are where they were left. A preset says where they go right after, so that stands)
    property var were: null
    readonly property var switched: widgets.map(w => !!Vars[w.key])
    onSwitchedChanged: {
        const before = were
        were = switched
        if (!before || !started) return
        const fresh = widgets.filter((w, i) => switched[i] && !before[i] && w.key !== "desktopIconsEnabled")
        if (fresh.length) { settling.names = settling.names.concat(fresh.map(w => w.name)); settling.restart() }
    }
    property bool started: false
    Timer { interval: 3000; running: true; onTriggered: root.started = true }
    Timer {
        id: settling
        property var names: []
        interval: 200
        onTriggered: {
            const which = names
            names = []
            for (const k in root.spots) {
                const s = root.spots[k], w = s.w * s.size, h = s.h * s.size
                if (which.indexOf(k.split("@")[0]) < 0 || root.waiting[k] || root.over(k, s.x, s.y, w, h) === 0) continue
                const at = root.free(k, s.x, s.y, w, h)
                root.place(k, { x: Math.round(at.x), y: Math.round(at.y), size: s.size })
                delete root.waiting[k]
            }
        }
    }
    // what the shell itself has standing on the desktop ({ screen: { x, y, width, height } }: the clock pill at an
    // edge): a widget saved under it stands beside it instead
    property var pills: ({})
    function pill(screen, box) { const p = Object.assign({}, pills); if (box) p[screen] = box; else delete p[screen]; pills = p }
    function beside(screen, x, y, w, h) {
        const p = screen ? pills[screen.name] : null
        if (!p || raised || x + w <= p.x || y + h <= p.y || x >= p.x + p.width || y >= p.y + p.height) return Qt.point(x, y)
        // (out by the shortest way there is)
        const ways = [[p.x + p.width + 12 - x, 0], [p.x - 12 - w - x, 0], [0, p.y + p.height + 12 - y], [0, p.y - 12 - h - y]]
            .filter(([a, b]) => x + a >= 0 && y + b >= 0 && x + a + w <= screen.width && y + b + h <= screen.height)
            .sort((a, b) => Math.abs(a[0] + a[1]) - Math.abs(b[0] + b[1]))
        return ways.length ? Qt.point(x + ways[0][0], y + ways[0][1]) : Qt.point(x, y)
    }
    // are there windows on the desktop you see on this screen
    function covered(screen) { const w = screen ? Hyprland.monitorFor(screen)?.activeWorkspace : null; return !!w && w.toplevels.values.length > 0 }

    // the desktop's menu, asked for by a widget (DesktopWidgets.qml opens it): `page` one of DesktopMenu's
    signal asked(var screen, real x, real y, string widget, string page)

    // the Settings app at one widget
    function settings(widget) {
        done()
        Quickshell.execDetached([Looks.scripts + "settings", "widgets/settings/" + widget])
    }
}
