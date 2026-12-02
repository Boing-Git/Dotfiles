import QtQuick

// A number heading for `to`, moved the way its shell moves things: on a spring (`spring`:
// { stiffness, dampingRatio }, stepped exactly as the shells' SpringValue steps it: Dial-E,
// Droplet) or along a curve (`bezier`: [x1, y1, x2, y2] over `duration` ms, a NumberAnimation
// on Qt's BezierSpline: Puffy). Read `value`. snap(v) jumps to v and heads on for `to` from
// there (a binding on `to` stays): snap(0) replays a 0 → 1 move, snap(to) puts it at rest.
// kick(speed) pushes a spring (a shake, a wobble).
Item {
    id: m
    visible: false

    property var spring: null
    property var bezier: null
    property real duration: 240
    property real to: 0
    property real epsilon: 0.001

    readonly property real value: spring ? sv.value : eased.v
    readonly property real velocity: spring ? sv.velocity : 0
    readonly property bool moving: spring ? sv.running : run.running

    SpringValue {
        id: sv
        stiffness: m.spring ? m.spring.stiffness : 380
        dampingRatio: m.spring ? m.spring.dampingRatio : 1
        epsilon: m.epsilon
    }
    QtObject { id: eased; property real v: 0 }
    NumberAnimation {
        id: run
        target: eased
        property: "v"
        duration: m.duration
        easing.type: Easing.BezierSpline
        // Qt takes whole cubic pieces only: the end point 1, 1 goes on
        easing.bezierCurve: m.bezier ? [m.bezier[0], m.bezier[1], m.bezier[2], m.bezier[3], 1, 1] : [0, 0, 1, 1, 1, 1]
    }

    onToChanged: go()
    function go() {
        if (spring) { sv.to = to; sv.start(); return }
        run.stop()
        if (Math.abs(to - eased.v) < 1e-9) return
        run.from = eased.v
        run.to = to
        run.start()
    }
    function snap(v) {
        run.stop()
        eased.v = v
        sv.snap(v)
        go()
    }
    function kick(speed) { if (spring) sv.kick(speed) }
}
