import QtQuick
import "curves.js" as C

// A bezier's two handles, dragged on the curve itself. x (time) stays within 0 … 1 so the
// curve never runs backwards; y may overshoot, within Hyprland's -1 … 2. The view widens to
// fit a handle pulled past it and only narrows again once you let go, so nothing under the
// hand jumps. `ghost` is drawn dashed: the curve as it was.
Item {
    id: root
    property var p: [0.2, 0, 0, 1]
    property var ghost: null
    property bool readOnly: false
    signal moved(var p)

    implicitWidth: 300
    implicitHeight: 300

    property real lo: -0.25
    property real hi: 1.25
    readonly property bool dragging: held > 0
    function fit() {
        const ys = [p[1], p[3]].concat(ghost ? [ghost[1], ghost[3]] : [])
        let l = Math.min(-0.25, Math.min.apply(null, ys) - 0.12), h = Math.max(1.25, Math.max.apply(null, ys) + 0.12)
        l = Math.max(-1.05, l); h = Math.min(2.05, h)
        if (dragging) { lo = Math.min(lo, l); hi = Math.max(hi, h) } else { lo = l; hi = h }
    }
    onPChanged: { fit(); canvas.requestPaint() }
    onGhostChanged: { fit(); canvas.requestPaint() }
    onDraggingChanged: if (!dragging) { fit(); canvas.requestPaint() }

    readonly property real pad: 18
    readonly property real side: Math.min(width, height) - 2 * pad
    readonly property real ox: (width - side) / 2
    function px(x) { return ox + x * side }
    function py(y) { return pad + (hi - y) / (hi - lo) * (height - 2 * pad) }
    function fromPx(mx, my) {
        const x = (mx - ox) / side, y = hi - (my - pad) / (height - 2 * pad) * (hi - lo)
        return [Math.max(0, Math.min(1, +x.toFixed(3))), Math.max(-1, Math.min(2, +y.toFixed(3)))]
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        opacity: 0              // (a canvas is black until it's drawn)
        onPainted: opacity = 1
        // (a new theme)
        Connections { target: Colors; function onPrimaryChanged() { canvas.requestPaint() } function onSurfaceChanged() { canvas.requestPaint() } }
        onPaint: {
            const g = getContext("2d")
            g.reset()
            // the unit square: 0 … 1 in time and progress
            g.fillStyle = Colors.surface_container_high
            g.fillRect(root.px(0), root.py(1), root.side, root.py(0) - root.py(1))
            g.strokeStyle = Colors.outline_variant
            g.lineWidth = 1
            for (const q of [0.25, 0.5, 0.75]) {
                g.beginPath(); g.moveTo(root.px(q), root.py(root.hi)); g.lineTo(root.px(q), root.py(root.lo)); g.stroke()
            }
            for (const v of [0, 1]) {
                g.beginPath(); g.moveTo(root.px(0), root.py(v)); g.lineTo(root.px(1), root.py(v)); g.stroke()
            }

            function curve(p, dashed, colour, width) {
                g.save()
                g.strokeStyle = colour; g.lineWidth = width; g.lineCap = "round"; g.lineJoin = "round"
                if (dashed) g.setLineDash([4, 4])
                g.beginPath()
                for (let i = 0; i <= 120; i++) {
                    const t = i / 120
                    const x = root.px(C.cubic(t, 0, p[0], p[2], 1)), y = root.py(C.cubic(t, 0, p[1], p[3], 1))
                    if (i === 0) g.moveTo(x, y); else g.lineTo(x, y)
                }
                g.stroke()
                g.restore()
            }
            if (root.ghost) curve(root.ghost, true, Colors.on_surface_variant, 1.5)
            // the handles' arms
            g.strokeStyle = Colors.tertiary
            g.lineWidth = 2
            g.beginPath(); g.moveTo(root.px(0), root.py(0)); g.lineTo(root.px(root.p[0]), root.py(root.p[1])); g.stroke()
            g.beginPath(); g.moveTo(root.px(1), root.py(1)); g.lineTo(root.px(root.p[2]), root.py(root.p[3])); g.stroke()
            curve(root.p, false, Colors.primary, 3)
        }
    }

    Repeater {
        model: 2
        SmoothText {
            required property int index
            x: root.px(0) - 6 - width
            y: root.py(index) - height / 2
            text: index
            font.family: Look.mono
            font.pixelSize: 11
            color: Colors.on_surface_variant
        }
    }

    // the two handles (a Repeater's delegates share this file's ids; an inline component wouldn't)
    property int held: 0
    Repeater {
        model: 2
        delegate: Rectangle {
            id: hd
            required property int index
            width: hm.pressed ? 22 : hm.containsMouse ? 20 : 16
            height: width
            radius: width / 2
            x: root.px(root.p[index * 2]) - width / 2
            y: root.py(root.p[index * 2 + 1]) - height / 2
            color: Colors.tertiary
            border.width: 3
            border.color: Colors.surface_container
            visible: !root.readOnly
            Behavior on width { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
            MouseArea {
                id: hm
                anchors.fill: parent
                anchors.margins: -10
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                onPressedChanged: root.held += pressed ? 1 : -1
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const at = mapToItem(root, mouse.x, mouse.y)
                    const xy = root.fromPx(at.x, at.y)
                    const next = root.p.slice()
                    next[hd.index * 2] = xy[0]
                    next[hd.index * 2 + 1] = xy[1]
                    root.moved(next)
                }
            }
        }
    }

    Component.onCompleted: fit()
}
