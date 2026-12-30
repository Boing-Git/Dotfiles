pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "../theme"

// The song's cover as the wallpaper: a layer of the shell over the real one (desktop/AlbumWallpaper.qml
// draws it), which is never touched. Every shell's player calls toggle() from its cover: the cover flies
// from there to the middle of the screen, and back into it when it's asked again. The next song shows its
// own; the music stopping, or a wallpaper being picked, takes it away.
Singleton {
    id: root

    property string url: ""          // the cover on the wallpaper ("" none)
    property bool shown: false       // it is there, or on its way there
    // "" (at rest), "wait" (its picture is loading), "out" (to the wallpaper), "back"
    property string phase: ""
    // how far along it is: 0 in the player, 1 on the wallpaper
    property real go: 0
    // where in the player it leaves from and comes back to: { screen, x, y, size, angle, path, item, turned }
    // in the screen's px, x and y its middle; null: it only fades
    property var home: null
    // the cover as big as the screen, for the glass that draws the wallpaper itself ("" not made)
    property string picture: ""

    // how much of itself the player's cover shows while it is out: none, it is on the wallpaper
    readonly property real left: phase === "out" || phase === "back" ? (go > 0 ? 0 : 1) : shown ? 0 : 1

    // the cover `item` shows, in the outline `path` (on a 0..100 grid; "" a circle)
    function toggle(art, item, path) {
        if (phase !== "") return
        // (over open windows it doesn't fly, it would go behind them as it lands: it fades in)
        home = Vars.reduceMotion || DesktopEdit.covered(item?.QsWindow.window?.screen) ? null : place(item, path)
        if (shown) { leave(); return }
        if (!art) return
        const whose = Mpris.players.values.find(p => p.trackArtUrl === art)
        from = whose ? whose.dbusName : ""
        url = art
        // (a cover already loaded takes off as the phase changes: the timer first)
        if (home) { go = 0; slow.restart(); phase = "wait" }
        else { go = 1; shown = true }
    }
    // (the wallpaper's layer has the picture: off it goes)
    function ready() {
        if (phase !== "wait") return
        slow.stop()
        phase = "out"
        shown = true
        flight.restart()
    }
    function leave() {
        slow.stop()
        if (phase === "wait") { phase = ""; url = ""; return }
        shown = false
        if (home) { phase = "back"; flight.restart() }
        else { flight.stop(); phase = ""; go = 0; gone.restart() }
    }
    function fade() { home = null; leave() }
    // a click on it: into the player it came from, or another that shows; none does, to where that one was
    function seen(i) { return !!i && i.visible && i.width > 0 && !!i.QsWindow.window && i.QsWindow.window.visible }
    property var covers: []         // the players' covers that can take it (each has a `path`)
    function collapse() {
        if (!shown || phase !== "") return
        const old = home && seen(home.item) ? home.item : null, item = old || covers.find(seen)
        if (Vars.reduceMotion || home && DesktopEdit.covered(Quickshell.screens.find(s => s.name === home.screen))) home = null
        else if (item) home = place(item, old ? home.path : item.path) || home
        leave()
    }

    SequentialAnimation {
        id: flight
        // (its window comes up first: no frame without a cover)
        PauseAnimation { duration: 60 }
        NumberAnimation {
            target: root
            property: "go"
            to: root.phase === "back" ? 0 : 1
            duration: root.phase === "back" ? 520 : 720
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.phase === "back" ? Vars.customStandard : Vars.customExpressiveSpatialSlow
        }
        // (the player's own cover is there before this one goes: they are in two windows)
        PauseAnimation { duration: 60 }
        onFinished: {
            const back = root.phase === "back"
            root.phase = ""
            if (back) { root.url = ""; root.home = null }
            else root.follow()
        }
    }
    // the player's cover goes on pulsing, and may move: it lands on it as it is now
    FrameAnimation {
        running: flight.running && root.home !== null
        onTriggered: {
            const h = root.home
            if (!root.seen(h.item)) return
            const now = root.place(h.item, h.item.path)
            if (now) root.home = Object.assign(now, { angle: h.angle, turned: h.turned })
        }
    }
    // a cover that won't load: nothing happens
    Timer { id: slow; interval: 4000; onTriggered: root.leave() }
    Timer { id: gone; interval: 500; onTriggered: if (!root.shown) root.url = "" }

    // where an item is on its screen, turned and scaled as it is
    function place(item, path) {
        const win = item ? item.QsWindow.window : null
        if (!win || !win.screen) return null
        const c = item.mapToItem(null, item.width / 2, item.height / 2), e = item.mapToItem(null, item.width, item.height / 2)
        const a = win.anchors, m = win.margins
        const at = (low, high, near, far, own, whole) => low ? near : high ? whole - own - far : (whole - own) / 2
        return { screen: win.screen.name, item: item, turned: item.rotation, path: path || "",
                 x: c.x + at(a.left, a.right, m.left, m.right, win.width, win.screen.width),
                 y: c.y + at(a.top, a.bottom, m.top, m.bottom, win.height, win.screen.height),
                 size: 2 * Math.hypot(e.x - c.x, e.y - c.y), angle: Math.atan2(e.y - c.y, e.x - c.x) * 180 / Math.PI }
    }

    // ── the music ──
    property var other: null        // the player the shell shows (desktop/DesktopWidgets.qml gives it: importing
                                    // the shell's folder here would go round in a circle)
    property string from: ""        // whose cover it is, by its name on the bus: its next songs show theirs
    readonly property var player: Mpris.players.values.find(p => p.dbusName === from) || other
    readonly property string playing: player && player.playbackState !== MprisPlaybackState.Stopped ? player.trackArtUrl || "" : ""
    onPlayingChanged: follow()
    function follow() {
        if (!shown || phase !== "") return
        // (between two songs a player may have no cover for a moment)
        if (playing === "") { quiet.restart(); return }
        quiet.stop()
        url = playing
    }
    Timer { id: quiet; interval: 2500; onTriggered: if (root.playing === "" && root.shown) root.fade() }

    // a wallpaper was picked: the cover makes room for it
    property var under: ({})
    function look(now) {
        const was = under
        under = now
        if (shown && Object.keys(was).some(s => was[s] !== now[s])) fade()
    }

    // a reload of the shell keeps it
    onShownChanged: kept.url = shown ? url : ""
    onUrlChanged: if (shown) kept.url = url
    onFromChanged: kept.from = from
    PersistentProperties {
        id: kept
        reloadableId: "albumWall"
        property string url: ""
        property string from: ""
        onReloaded: if (url !== "" && !root.shown) { const u = url; root.from = from; root.url = u; root.go = 1; root.shown = true }
    }
}
