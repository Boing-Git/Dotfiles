import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Droplet's OSDs: the volume and the brightness. A change shows a drop that comes out of the
// middle of Droplet's edge and hangs from it on a strand of liquid, with the level as a curved
// slider round it (Slider.qml, as the circles' own): press on the band and drag, or use the
// wheel. Keep changing it with the keys and the drop goes back into the edge while the slider
// straightens and thins into a slim bar along it, as iOS does; put the mouse on the bar and it
// bends back round the drop. It goes a
// moment after the last change (not while the mouse is on it). A click on the volume's drop
// mutes. Nothing shows while Droplet's circles are out: they have their own sliders.
//
// The volume shows by itself (PipeWire says when it changes). The brightness only through the
// keys' commands, as Dial-E's does (a DDC monitor can't say when it was changed):
//   qs ipc call volume up | down | mute | open | toggle | close
//   qs ipc call brightness up | down | set 40 | open | toggle | close
PanelWindow {
    id: osd

    // true while Droplet's circles are out (shell.qml)
    property bool busy: false

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "droplet-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: kind !== ""
    // only the drop and its band, or the slim bar, take the mouse
    mask: Region { item: hit }

    // ── settings ── px and ms
    // the drop: its radius and how far its middle comes out from the edge; the band's middle
    // line round it and how wide it opens (degrees); the liquid behind the edge it hangs from
    readonly property real dropR: 30
    readonly property real dropOut: 124
    readonly property real bandR: 100
    readonly property real bandSweep: 160
    readonly property real edgeR: 58
    // the slim bar along the edge: its length, thickness and how far its middle is from the edge
    readonly property real slimLength: 260
    readonly property real slimThick: 12
    readonly property real slimOut: 26
    // how long it stays after the last change, and what one up / down is
    readonly property int hold: 1000
    readonly property real step: 0.05

    // the screen's size (the window's own has none yet while it's hidden)
    readonly property real sw: screen ? screen.width : width
    readonly property real sh: screen ? screen.height : height

    // ── the edge ── (Settings → Edge) the point `d` px out from the middle of the edge
    readonly property string side: Settings.edge
    readonly property bool across: side === "top" || side === "bottom"
    function point(d) {
        return side === "right" ? Qt.point(sw - d, sh / 2) : side === "left" ? Qt.point(d, sh / 2)
            : side === "top" ? Qt.point(sw / 2, d) : Qt.point(sw / 2, sh - d)
    }
    // the band opens into the screen; its 0% end is on the left (top, bottom) or at the bottom
    // (left, right)
    readonly property real inward: side === "right" ? Math.PI : side === "left" ? 1 : side === "top" ? Math.PI / 2 : -Math.PI / 2
    readonly property real turn: side === "top" || side === "left" ? 1 : -1
    readonly property real a0: inward + turn * bandSweep / 2 * Math.PI / 180
    readonly property real sweep: -turn * bandSweep * Math.PI / 180

    // ── what it shows ── "volume", "brightness" or "" (nothing out); `slim`: the bar instead of
    // the drop; `out`: false while it goes
    property string kind: ""
    property bool slim: false
    property bool out: false
    // the workspace you're on (Hyprland), and how many the workspace slider spans
    readonly property int workspace: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property int workspaces: 10
    readonly property real level: kind === "brightness" ? Tree.bright : kind === "workspace" ? (workspace - 1) / (workspaces - 1)
        : Tree.muted ? 0 : Tree.level
    readonly property string icon: kind === "brightness" ? "brightness_6" : kind === "workspace" ? "counter_" + workspace % 10
        : Tree.volumeIcon
    function nodeFor(k) {
        if (k === "brightness") return Tree.slider("Brightness", "brightness_6", Tree.bright, Tree.setBrightness)
        if (k !== "workspace") return Tree.slider("Volume", osd.icon, Tree.muted ? 0 : Tree.level, Tree.setVolume)
        // a step a workspace. It goes there when let go: going moves the focus, which would end the drag
        const n = workspaces - 1, at = v => Math.round(v * n) + 1
        return { label: "Workspace", icon: "", leaf: true, slider: true, late: true, value: (workspace - 1) / n, step: 1 / n, ticks: n,
            shown: v => String(at(v)), set: v => {
                own.restart()
                if (at(v) === osd.workspace) return
                if (Tree.demo) console.log("circle shell (demo): workspace " + at(v))
                else Tree.toWorkspace(at(v))
            } }
    }

    // ── showing ── a change from the keys: out with the drop, or (already out for the same
    // thing) the slim bar, as the keys go on. The mouse on it keeps it full
    function press(k) {
        if (busy) return
        Sounds.tick()
        if (out && kind === k) setSlim(!area.containsMouse)
        else show(k)
        hideTimer.restart()
    }
    // a change PipeWire reports: not the startup's first reports, nor the echo of this OSD's own
    property bool armed: false
    Timer { interval: 1500; running: true; onTriggered: osd.armed = true }
    Timer { id: own; interval: 400 }
    function changed(k) { if (armed && !own.running && !area.pressed) press(k) }

    // out, full (the drop and its band)
    function show(k) {
        goneTimer.stop()
        if (sinking) { sinking = false; takeIn() }
        if (kind !== k) takeIn()
        kind = k
        out = true
        slim = false
        bringOut()
        hideTimer.restart()
    }
    function setSlim(on) {
        if (slim === on) return
        slim = on
        if (on) dropIn(); else bringOut()
    }
    // going: the drop back into the edge, and the slider straight and slim, sliding into it
    function hide() {
        if (!out) return
        out = false
        dropIn()
        sinking = true
        goneTimer.restart()
    }
    // 0: the band curved round the drop, 1: the slim bar straight along the edge (on its way
    // between, it bends straight and thins)
    property bool sinking: false
    property real flat: slim || sinking ? 1 : 0
    // how far the slim bar has slid in past the edge
    property real sunk: sinking ? slimOut + slimThick + 20 : 0
    // (bouncy springs: it overshoots and settles, as Droplet's drops do)
    Behavior on sunk { SpringAnimation { spring: 5; damping: Shared.reduceMotion ? 0.5 : 0.22; epsilon: 0.5 } }
    Behavior on flat { SpringAnimation { spring: 5; damping: Shared.reduceMotion ? 0.5 : 0.24; epsilon: 0.005 } }
    Timer {
        id: hideTimer
        interval: osd.hold
        onTriggered: if (area.containsMouse || area.pressed) restart(); else osd.hide()
    }
    Timer {
        id: goneTimer
        interval: 560
        onTriggered: { osd.takeIn(); osd.sinking = false; osd.kind = ""; osd.slim = false }
    }
    // one key's step: set, and shown as a change from the keys (its PipeWire echo is not another)
    function stepBy(k, d) {
        own.restart()
        nodeFor(k).set(Math.max(0, Math.min(1, (k === "brightness" ? Tree.bright : Tree.level) + d * step)))
        press(k)
    }
    function mute() {
        own.restart()
        if (Tree.demo) console.log("circle shell (demo): mute")
        else Tree.toggleMute()
    }

    // ── the drop and the band ── made as they come out; told to go, each goes back into the
    // edge (its own way) and is gone
    property Item drop: null
    property Item band: null
    function bringOut() {
        if (drop && drop.role !== "gone") return
        const hidden = point(-(dropR + 6)), at = point(dropOut)
        drop = dropC.createObject(layer, {
            node: { label: "", icon: icon, leaf: false }, r: dropR, role: "seed",
            toX: hidden.x, toY: hidden.y, homeX: at.x, homeY: at.y
        })
        drop.toX = at.x
        drop.toY = at.y
        if (band) return
        band = bandC.createObject(layer, {
            node: nodeFor(kind), cx: at.x, cy: at.y, radius: bandR, a0: a0, sweep: sweep, reach: 10,
            flatMid: point(slimOut), flatAngle: across ? 0 : -Math.PI / 2, flatLength: slimLength, flatTrack: slimThick
        })
        band.flat = Qt.binding(() => osd.flat)
        band.flatMid = Qt.binding(() => osd.point(osd.slimOut - osd.sunk))
    }
    function dropIn() {
        const hidden = point(-(dropR + 6))
        if (drop && drop.role !== "gone") drop.leaveInto(hidden.x, hidden.y)
    }
    function takeIn() {
        dropIn()
        if (band) band.leave()
        band = null
    }
    // the level changed (the keys, PipeWire): the band and the drop's symbol follow, unless the
    // band was just moved by hand
    onLevelChanged: {
        if (band && !band.hot && Date.now() - band.touched > 1500) { band.node = nodeFor(kind); band.value = band.node.value }
        if (drop && drop.role !== "gone") drop.node = { label: "", icon: icon, leaf: false }
    }

    // a move to another workspace (the keys, a click on a window, ...)
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() { osd.changed("workspace") }
    }
    Connections {
        target: Tree
        function onLevelChanged() { osd.changed("volume") }
        function onMutedChanged() { osd.changed("volume") }
    }
    // the brightness as it is now, for the first key
    Component.onCompleted: void Tree.bright

    IpcHandler {
        target: "volume"
        function up(): void { osd.stepBy("volume", 1) }
        function down(): void { osd.stepBy("volume", -1) }
        function mute(): void { osd.mute(); osd.press("volume") }
        function open(): void { if (!osd.busy) osd.show("volume") }
        function toggle(): void { if (osd.out && osd.kind === "volume") osd.hide(); else open() }
        function close(): void { osd.hide() }
    }
    IpcHandler {
        target: "workspaces"
        function open(): void { if (!osd.busy) osd.show("workspace") }
        function toggle(): void { if (osd.out && osd.kind === "workspace") osd.hide(); else open() }
        function close(): void { osd.hide() }
    }
    IpcHandler {
        target: "brightness"
        function up(): void { osd.stepBy("brightness", 1) }
        function down(): void { osd.stepBy("brightness", -1) }
        function set(percent: int): void { own.restart(); osd.nodeFor("brightness").set(Math.max(0, Math.min(100, percent)) / 100); osd.press("brightness") }
        function open(): void { if (!osd.busy) osd.show("brightness") }
        function toggle(): void { if (osd.out && osd.kind === "brightness") osd.hide(); else open() }
        function close(): void { osd.hide() }
    }

    // the glass it's all made of, in the Liquid Glass design (Glass.qml)
    // (a workspace is still sliding by as its drop comes out: no picture of that)
    Glass { id: pane; anchors.fill: parent; awake: osd.visible; clear: osd.kind !== "workspace" }

    // (its place here when it isn't glass: a shape that comes back from the glass is put last, over everything)
    Item { id: strand; anchors.fill: parent }

    // the strand of liquid from behind the edge to the drop (under it)
    Goo {
        parent: pane.on ? pane.shapes : strand
        z: pane.on ? -1 : 0
        anchors.fill: parent
        visible: !!osd.drop
        readonly property point body: osd.point(-osd.edgeR)
        ax: body.x
        ay: body.y
        ar: osd.edgeR
        bodyA: true
        bx: osd.drop ? osd.drop.cx : body.x
        by: osd.drop ? osd.drop.cy : body.y
        br: osd.drop ? osd.drop.reach(ax, ay) * osd.drop.size : 0
        color: osd.drop ? osd.drop.paint : "transparent"
        spread: 0.7
        thread: 8
    }
    Item { id: layer; anchors.fill: parent; readonly property Item glass: pane }
    Component { id: dropC; Bubble {} }
    Component { id: bandC; Slider {} }

    // beside the slim bar: what it is, and how much
    Rectangle {
        readonly property point p: osd.point(osd.slimOut - osd.sunk + osd.slimThick / 2 + 12 + (osd.across ? height : width) / 2)
        x: p.x - width / 2
        y: p.y - height / 2
        width: says.implicitWidth + 20
        height: 30
        radius: height / 2
        color: Colors.surface_container
        opacity: osd.slim && osd.out ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        Row {
            id: says
            anchors.centerIn: parent
            spacing: 6
            SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: osd.icon; size: 18; color: Colors.on_surface }
            SmoothText {
                anchors.verticalCenter: parent.verticalCenter
                text: osd.band ? osd.band.words : ""
                visible: osd.kind !== "workspace"
                font.pixelSize: 13
                font.weight: 600
                color: Colors.on_surface
            }
        }
    }

    // what takes the mouse: round the drop and its band, or the slim bar with a margin
    Item {
        id: hit
        readonly property point at: osd.point(osd.slim ? osd.slimOut : osd.dropOut)
        readonly property real along: osd.slim ? osd.slimLength + 32 : 2 * (osd.bandR + 64)
        readonly property real deep: osd.slim ? osd.slimThick + 40 : 2 * (osd.bandR + 64)
        width: !osd.out ? 0 : osd.across ? along : deep
        height: !osd.out ? 0 : osd.across ? deep : along
        x: at.x - width / 2
        y: at.y - height / 2
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        // the mouse on the slim bar: the drop comes out again
        onContainsMouseChanged: if (containsMouse && osd.out && osd.slim) osd.setSlim(false)
        property bool sliding: false
        cursorShape: sliding ? Qt.ClosedHandCursor : containsMouse && osd.band && !isNaN(osd.band.valueAt(mouseX, mouseY)) ? Qt.PointingHandCursor : Qt.ArrowCursor

        onPressed: mouse => {
            const b = osd.band
            if (b && b.press(mouse.x, mouse.y)) { sliding = true; own.restart(); return }
            // a click on the volume's drop: mute
            const d = osd.drop
            if (d && osd.kind === "volume" && Math.hypot(mouse.x - d.cx, mouse.y - d.cy) <= d.r + 6) { Sounds.play("tap"); d.flash(); osd.mute() }
        }
        onPositionChanged: mouse => {
            if (!sliding || !osd.band) return
            own.restart()
            osd.band.drag(mouse.x, mouse.y)
        }
        onReleased: done()
        onCanceled: done()
        function done() {
            if (!sliding) return
            sliding = false
            own.restart()
            if (osd.band) osd.band.commit()
            hideTimer.restart()
        }
        onWheel: wheel => {
            const b = osd.band
            if (!b) return
            own.restart()
            b.value = Math.max(0, Math.min(1, b.value + (wheel.angleDelta.y > 0 ? 1 : -1) * (b.node.step || osd.step)))
            b.commit()
            hideTimer.restart()
        }
    }
}
