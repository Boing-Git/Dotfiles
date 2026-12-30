import QtQuick
import QtQuick.Shapes

// A slider along a curve: a band along the arc where a group's circles fan out round the circle
// you hold (shell.qml places it), or the OSD's (Osd.qml), which straightens into a slim bar along
// the screen's edge. Drag the held circle onto the band, or press on the band and drag along
// it: where it is, is the level (live as you move, kept when you let go). The keys and the
// wheel move it a step. Its node (Tree.qml: slider(), or shell.qml's scroll slider for a long
// list) gives `label`, `icon`, `value` (0..1) and `set(v)`, and may give `late` (set only when let go), `step` (one key or
// wheel notch), `shown(v)` (the level in words), `scroll`, and `ticks` (a ticked slider: that
// many steps, a tick at each, and it snaps to them, as M3E's discrete slider).
//
// A level is M3E's large slider: a 56 px track, 16 px round at its ends and 2 px beside the
// handle, the handle a 4 px bar 12 px longer than the track is thick (2 px while held) with 6 px
// gaps either side, a stop dot at the 100% end, the node's symbol inset at the start, and while
// it's held the level in a bubble over the handle. A scroll (a long list) is a seekbar: a thin
// line, wavy as far as the list has come while it flows (M3E's wavy progress).
Item {
    id: root

    property var node: ({})

    // the glass its tracks are made of (the Liquid Glass design: Glass.qml), or null: flat
    property Item glass: parent && parent.glass ? parent.glass : null
    readonly property bool glassy: !!glass && glass.on
    readonly property bool seek: !!node.scroll
    readonly property int ticks: node.ticks || 0

    // ── where it lies ── round (cx, cy) at `radius`, from angle a0 (radians, value 0) over
    // `sweep` (signed: the way value grows). With `flat` 1 it lies straight instead, `flatLength`
    // long, round `flatMid`, value growing towards `flatAngle` (radians), its track `flatTrack`
    // thick; in between it's on its way, bending straight and thinning as it goes
    property real cx: 0
    property real cy: 0
    property real radius: 170
    property real a0: 0
    property real sweep: 1
    property real flat: 0
    property point flatMid: Qt.point(0, 0)
    property real flatAngle: 0
    property real flatLength: 240
    property real flatTrack: 12

    // ── sizes (px) ── M3E large slider; the seekbar after M3E's wavy progress, drawn twice as
    // thick (8 px, a 44 px handle) so the timeline and a long list's Scroll are easy to see and hit
    readonly property real fullTrack: seek ? 8 : 56
    // `flat` as far as where it lies, its thickness and length go: a spring's overshoot past 1
    // only wobbles its bend and its angle, it never throws it off its place (or off the screen)
    readonly property real flatKept: Math.max(0, Math.min(1, flat))
    readonly property real track: fullTrack + (flatTrack - fullTrack) * flatKept
    readonly property real corner: Math.min(16, track / 2)
    readonly property real innerCorner: Math.min(2, track / 2)
    readonly property real handleLength: seek ? 44 : track + 12
    readonly property real handleWidth: seek ? (hot ? 4 : 6) : (hot ? 2 : 4)
    readonly property real handleGap: seek ? 6 : 4 + 2 * Math.min(1, track / 40)
    readonly property real stopSize: 4
    readonly property real stopInset: seek ? 0 : Math.min(6, track / 4)
    readonly property real iconSize: 24
    readonly property real iconInset: 16
    // the wave of a flowing seekbar: how high, how long one wave is, and ms for one wave to pass
    readonly property real waveHeight: 5
    readonly property real waveLength: 56
    readonly property int waveTravel: 1000

    // how far off the band (px) or past its ends (share of it) still counts as on it
    property real reach: seek ? 20 : 12
    property real past: 0.12

    // the level; follows the node unless a circle is on it
    property real value: node.value || 0
    property bool hot: false
    // the level in words ("40%", "1:20 / 3:05")
    readonly property string words: node.shown ? node.shown(value) : Math.round(value * 100) + "%"

    // the level as drawn: a jump that isn't a drag (a click, a key, the wheel, a change from
    // outside) glides there, on a spring that overshoots a touch
    property real shown: value
    Behavior on shown { enabled: !root.hot && root.rate === 0; SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.32; epsilon: 0.002 } }

    // 0 → 1 as it comes out (the band draws itself from its start), back to 0 as it goes
    property real reveal: 0
    Component.onCompleted: reveal = 1
    Behavior on reveal {
        id: revealing
        SequentialAnimation {
            PauseAnimation { duration: revealing.targetValue === 1 ? 0 : 60 }
            NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
        }
    }
    // what is on it (its icon, its ticks, its name) once it is all there, and gone before it goes
    property bool leaving: false
    property real held: reveal > 0.98 && !leaving ? 1 : 0
    ContentFade on held {}

    anchors.fill: parent

    // ── the curve ── its middle, the way value grows there (t), the side it bends to (n), its
    // length and its bend (1 / radius; 0: straight). Everything is laid along it by `u`, px from
    // its middle (negative: towards 0)
    readonly property real am: a0 + sweep / 2
    readonly property real side: sweep >= 0 ? 1 : -1
    readonly property real mx: cx + radius * Math.cos(am) + (flatMid.x - cx - radius * Math.cos(am)) * flatKept
    readonly property real my: cy + radius * Math.sin(am) + (flatMid.y - cy - radius * Math.sin(am)) * flatKept
    readonly property real arcAngle: am + side * Math.PI / 2
    readonly property real angle: arcAngle + turnTo(arcAngle, flatAngle) * flat
    readonly property real tx: Math.cos(angle)
    readonly property real ty: Math.sin(angle)
    readonly property real nx: -ty * side
    readonly property real ny: tx * side
    readonly property real length: Math.abs(sweep) * radius + (flatLength - Math.abs(sweep) * radius) * flatKept
    readonly property real bend: (1 - flat) / radius
    // the short way round from angle a to angle b
    function turnTo(a, b) {
        let d = b - a
        while (d > Math.PI) d -= 2 * Math.PI
        while (d <= -Math.PI) d += 2 * Math.PI
        return d
    }
    // the point `u` along, `off` px off it (towards the side it bends to)
    function pointAt(u, off) {
        const a = bend * u, s = bend > 1e-5 ? Math.sin(a) / bend : u, c = bend > 1e-5 ? (1 - Math.cos(a)) / bend : 0
        const sx = nx * Math.cos(a) - tx * Math.sin(a), sy = ny * Math.cos(a) - ty * Math.sin(a)
        return Qt.point(mx + tx * s + nx * c + sx * off, my + ty * s + ny * c + sy * off)
    }
    // the way it runs at `u` (radians)
    function dirAt(u) { return Math.atan2(ty * Math.cos(bend * u) + ny * Math.sin(bend * u), tx * Math.cos(bend * u) + nx * Math.sin(bend * u)) }

    // the level at (x, y), or NaN when that's not on the band. `loose` (a drag that began on
    // the band): any distance from it counts, and past its ends is past 0 and 1
    function valueAt(x, y, loose) {
        const lx = (x - mx) * tx + (y - my) * ty, ly = (x - mx) * nx + (y - my) * ny, k = bend
        let u, off
        if (k > 1e-5) {
            // (a drag can go past the curve's middle: held off it there, so the level doesn't flip to the other end)
            const deep = 1 - ly * k
            u = Math.atan2(lx * k, loose ? Math.max(Math.min(0.35, Math.cos(k * length / 2)), deep) : deep) / k
            off = 1 / k - Math.hypot(lx, 1 / k - ly)
        } else {
            u = lx
            off = ly
        }
        const t = u / length + 0.5
        if (loose) return t
        if (Math.abs(off) > Math.max(track, handleLength) / 2 + reach || t < -past || t > 1 + past) return NaN
        return Math.max(0, Math.min(1, t))
    }

    // when it was last moved by hand (ms): what it set may take a moment to come back from the
    // system (PipeWire, ddcutil), so until then it keeps showing what was set (shell.qml: look)
    property real touched: 0

    // a circle on it at `v`: shown at once, set at most every 120 ms (ddcutil is slow)
    function slide(v) {
        if (ticks > 0) v = Math.round(v * ticks) / ticks
        value = v
        touched = Date.now()
        tick()
        if (node.late) return
        if (!throttle.running) { node.set(v); throttle.start() }
        else throttle.pending = true
    }
    // the mouse on it, as on any slider: a press on the track jumps there, one on the handle takes hold of
    // it where it is, and the drag keeps that hold (`grip`) until it's let go. False: not on the band
    property real grip: 0
    function press(x, y) {
        const v = valueAt(x, y)
        if (isNaN(v)) return false
        grip = Math.abs(v - value) * length <= 24 ? value - v : 0
        hot = true
        slide(v + grip)
        return true
    }
    function drag(x, y) { slide(Math.max(0, Math.min(1, valueAt(x, y, true) + grip))) }

    // let go on it: set where it is now
    function commit() {
        touched = Date.now()
        tick()
        throttle.stop()
        throttle.pending = false
        node.set(value)
        hot = false
        handle.kick()
    }
    // moved by hand: a tick for every step it passes
    property int notch: -1
    function tick() {
        const n = Math.round(value * (ticks || 1 / (node.step || 0.05)))
        if (n !== notch) { notch = n; Sounds.tick() }
    }
    Timer {
        id: throttle
        property bool pending: false
        interval: 120
        onTriggered: if (pending) { pending = false; root.node.set(root.value); start() }
    }

    // told to go: it draws itself back in, then is destroyed
    function leave() {
        hot = false
        leaving = true
        reveal = 0
        goner.start()
    }
    Timer {
        id: goner
        interval: 400
        onTriggered: root.destroy()
    }

    readonly property real deg: 180 / Math.PI
    // the start, the far end as drawn so far, and the handle, as `u`
    readonly property real u0: -length / 2
    readonly property real uEnd: u0 + length * reveal
    readonly property real uAt: u0 + length * shown * reveal
    readonly property real cut: handleGap + handleWidth / 2

    // the handle: its middle and length (the keys' ring goes round it: shell.qml)
    readonly property point knob: pointAt(uAt, 0)
    readonly property real knobX: knob.x
    readonly property real knobY: knob.y
    readonly property real knobD: handleLength

    // a stretch of track from a to b (as `u`), `ra` round at a and `rb` at b: its two edges follow
    // the curve, its corners are rounded ("" when it's too short). An end that faces the handle
    // (`handleA` / `handleB`) runs parallel to the handle, so the gap beside it is the same all
    // along it: on a curve a square end would leave a wedge, wide outside and narrow inside
    function band(a, b, ra, rb, handleA, handleB) {
        const h = track / 2, f = v => v.toFixed(2), R = bend > 1e-5 ? 1 / bend : 0
        // how much further from the handle an end lies at `off` (towards the curve's middle)
        const lean = off => R > 0 ? R * (Math.asin(Math.min(1, cut / Math.max(cut, R - off))) - Math.asin(Math.min(1, cut / R))) : 0
        const ea = off => handleA ? a + lean(off) : a
        const eb = off => handleB ? b - lean(off) : b
        const inner = eb(h) - ea(h)
        if (inner < 0.5 || b - a < 0.5) return ""
        ra = Math.min(ra, h, inner / 2)
        rb = Math.min(rb, h, inner / 2)
        const p = (u, off) => { const q = pointAt(u, off); return f(q.x) + " " + f(q.y) }
        const n = Math.max(2, Math.ceil((b - a - ra - rb) / 6))
        const edge = (off, from, to) => {
            let s = ""
            for (let i = 1; i <= n; i++) s += " L " + p(from + (to - from) * i / n, off)
            return s
        }
        return "M " + p(ea(h) + ra, h) + edge(h, ea(h) + ra, eb(h) - rb)
            + " Q " + p(eb(h), h) + " " + p(eb(h - rb), h - rb) + " L " + p(eb(rb - h), rb - h)
            + " Q " + p(eb(-h), -h) + " " + p(eb(-h) - rb, -h) + edge(-h, eb(-h) - rb, ea(-h) + ra)
            + " Q " + p(ea(-h), -h) + " " + p(ea(ra - h), ra - h) + " L " + p(ea(h - ra), h - ra)
            + " Q " + p(ea(h), h) + " " + p(ea(h) + ra, h) + " Z"
    }

    // ── the seekbar's wave ── it rises while the list flows (a drag, a key, the wheel) and
    // settles flat a moment after; it travels along while it's up. A playing timeline (its node's
    // `rate`: share of the band a second) moves on by itself between the shell's looks and keeps
    // its wave up all the while (M3E's media seekbar: wavy while playing, flat while paused)
    Timer { id: flowing; interval: 700 }
    onValueChanged: flowing.restart()
    readonly property real rate: seek ? node.rate || 0 : 0
    FrameAnimation {
        running: root.rate > 0 && !root.hot
        onTriggered: root.value = Math.min(1, root.value + frameTime * root.rate)
    }
    property real wave: seek && !Shared.reduceMotion && (hot || flowing.running || rate > 0) ? waveHeight : 0
    Behavior on wave { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    property real phase: 0
    NumberAnimation on phase {
        from: 0; to: 2 * Math.PI
        duration: root.waveTravel
        loops: Animation.Infinite
        running: root.wave > 0.05
    }
    // points along it from a to b (as `u`), the wave on them (a line, not a band)
    function line(a, b, wavy) {
        const n = Math.max(2, Math.ceil(Math.abs(b - a) / 3))
        const pts = []
        for (let i = 0; i <= n; i++) {
            const u = a + (b - a) * i / n
            pts.push(pointAt(u, wavy ? wave * Math.sin(2 * Math.PI * (u - u0) / waveLength - phase) : 0))
        }
        return pts
    }

    // a level: the active and the inactive track, cut round the handle
    Shape {
        parent: root.glassy ? root.glass.shapes : root
        z: root.glassy ? 0 : -1       // (under the handle and symbols, however often it moves)
        anchors.fill: parent
        visible: !root.seek
        preferredRendererType: Shape.CurveRenderer
        opacity: Math.min(1, root.reveal * 1.6)
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.glassy ? root.glass.paint("active") : Colors.primary
            PathSvg { path: root.seek ? "" : root.band(root.u0, root.uAt - root.cut, root.corner, root.innerCorner, false, true) }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.glassy ? root.glass.paint("quiet") : Settings.frosted(Colors.secondary_container)
            PathSvg { path: root.seek ? "" : root.band(root.uAt + root.cut, root.uEnd, root.innerCorner, root.corner, true, false) }
        }
    }

    // a scroll: the seekbar's two lines (the curve renderer: smooth edges on a 4 px line)
    Shape {
        anchors.fill: parent
        visible: root.seek
        preferredRendererType: Shape.CurveRenderer
        opacity: Math.min(1, root.reveal * 1.6)
        ShapePath {
            strokeColor: Colors.primary
            strokeWidth: root.track
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: root.seek && root.uAt - root.cut > root.u0 ? root.line(root.u0, root.uAt - root.cut, true) : [] }
        }
        ShapePath {
            strokeColor: Colors.secondary_container
            strokeWidth: root.track
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.seek && root.uEnd > root.uAt + root.cut ? root.line(root.uAt + root.cut, root.uEnd, false) : [] }
        }
    }

    // a ticked slider's ticks, one a step (not under the handle or its gaps): on the active track
    // in its ink, on the inactive one in primary
    Repeater {
        model: root.ticks > 0 && !root.seek ? root.ticks + 1 : 0
        Rectangle {
            required property int index
            readonly property real u: root.u0 + root.stopInset + root.stopSize / 2 + (root.length - 2 * root.stopInset - root.stopSize) * index / root.ticks
            readonly property point p: root.pointAt(u, 0)
            width: root.stopSize
            height: width
            radius: width / 2
            x: p.x - width / 2
            y: p.y - height / 2
            color: u < root.uAt ? Colors.on_primary : Colors.primary
            opacity: root.held
            visible: u <= root.uEnd && Math.abs(u - root.uAt) > root.cut + root.stopSize
        }
    }

    // the stop dot at the 100% end, on the inactive track (gone once the handle reaches it)
    Rectangle {
        readonly property real u: root.uEnd - root.stopInset - root.stopSize / 2
        readonly property point p: root.pointAt(u, 0)
        width: root.stopSize
        height: width
        radius: width / 2
        x: p.x - width / 2
        y: p.y - height / 2
        color: Colors.primary
        opacity: root.held
        visible: root.ticks === 0 && u - root.stopSize > root.uAt + root.cut
    }

    // the node's symbol, inset at the start of the active track, or (while that is too short to
    // hold it) of the inactive one, just past the handle, as M3E does. Only while the track is
    // thick enough to hold it
    SymbolIcon {
        readonly property real room: root.iconInset * 2 + root.iconSize
        readonly property bool onActive: root.uAt - root.cut - root.u0 >= room
        readonly property real u: (onActive ? root.u0 : root.uAt + root.cut) + root.iconInset + root.iconSize / 2
        readonly property point p: root.pointAt(u, 0)
        visible: !root.seek && (onActive || root.uEnd - root.uAt - root.cut >= room)
        x: p.x - width / 2
        y: p.y - height / 2
        rotation: 0
        text: root.node.icon || ""
        size: root.iconSize
        color: onActive ? Colors.on_primary : Colors.on_secondary_container
        opacity: root.held * Math.max(0, Math.min(1, (root.track - 30) / 20))
    }

    // the handle: a bar across the track at the level (thinner while held), with a little pop
    // when a level is let go
    Rectangle {
        id: handle
        width: root.handleWidth
        height: root.handleLength
        radius: width / 2
        x: root.knobX - width / 2
        y: root.knobY - height / 2
        rotation: root.dirAt(root.uAt) * root.deg
        antialiasing: true
        color: Colors.primary
        opacity: root.reveal
        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        scale: 1 + bump
        property real bump: 0
        function kick() { if (!Shared.reduceMotion) pop.restart() }
        SequentialAnimation on bump {
            id: pop
            running: false
            NumberAnimation { to: 0.18; duration: 90; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            NumberAnimation { to: 0; duration: 320; easing.type: Easing.OutBack }
        }
    }

    // while it's held: the level in a bubble just past the handle, outside the band (M3E's value
    // indicator: inverse surface)
    Rectangle {
        readonly property real out: Math.max(root.track, root.handleLength) / 2 + 10 + height / 2
        readonly property point p: root.pointAt(root.uAt, -out)
        readonly property bool up: root.hot && !root.seek
        width: Math.max(height, number.implicitWidth + 16)
        height: 30
        radius: height / 2
        x: p.x - width / 2
        y: p.y - height / 2
        color: Colors.inverse_surface
        scale: up ? 1 : 0.4
        opacity: up ? 1 : 0
        Behavior on scale { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.005 } }
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        SmoothText {
            id: number
            anchors.centerIn: parent
            text: root.node.shown ? root.node.shown(root.value) : Math.round(root.value * 100)
            font.pixelSize: 12
            font.weight: 700
            color: Colors.inverse_on_surface
            opacity: parent.up && parent.opacity > 0.98 ? 1 : 0
            ContentFade on opacity {}
        }
    }

    // its name and level, just outside the middle of the band (however the pill lies to it);
    // gone as it straightens into a slim bar
    Rectangle {
        readonly property real gapOut: Math.max(root.track, root.handleLength) / 2 + 8
            + Math.abs(root.nx) * width / 2 + Math.abs(root.ny) * height / 2
        readonly property point p: root.pointAt(0, -gapOut)
        x: p.x - width / 2
        y: p.y - height / 2
        width: named.implicitWidth + 18
        height: named.implicitHeight + 7
        radius: height / 2
        color: root.hot ? Colors.tertiary_container : Colors.surface_container
        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        opacity: root.reveal * (1 - root.flatKept)
        visible: opacity > 0.01
        SmoothText {
            id: named
            anchors.centerIn: parent
            text: (root.node.label || "") + "  ·  " + root.words
            font.pixelSize: 12
            font.weight: 600
            color: root.hot ? Colors.on_tertiary_container : Colors.on_surface
            opacity: root.held
        }
    }
}
