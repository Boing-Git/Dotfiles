import QtQuick
import "curves.js" as C

// A move from 0 to 1 over real time (ms along the bottom): the curve being edited, a dashed
// ghost of what it was, where it stays within 1 % (springs), and a dot riding the curve while
// a preview plays (`playhead`, seconds; < 0 hides it). `run`s come from curves.js.
Item {
    id: root
    property var run: null
    property var ghost: null
    property real playhead: -1
    property bool showSettle: true
    property real span: 0          // fixed time span (s); 0 = fit the curves

    implicitHeight: 220

    // a spring is shown until a while after it settles (its tail is too small to see)
    function end(r) { return !r ? 0 : showSettle ? Math.min(r.duration, Math.max(r.settle * 1.6, 0.12)) : r.duration }
    readonly property real tMax: span > 0 ? span : Math.max(0.15, Math.max(end(run), end(ghost)) * 1.08)
    readonly property real vMax: Math.max(1.12, 1 + Math.max(run ? run.overshoot : 0, ghost ? ghost.overshoot : 0) + 0.06)
    readonly property real vMin: Math.min(-0.06, -Math.max(run ? run.undershoot || 0 : 0, ghost ? ghost.undershoot || 0 : 0) - 0.06)
    readonly property real padL: 44
    readonly property real padR: 14
    readonly property real padT: 12
    readonly property real padB: 26
    function px(t) { return padL + t / tMax * (width - padL - padR) }
    function py(v) { return padT + (vMax - v) / (vMax - vMin) * (height - padT - padB) }

    // the times along the bottom: round steps, as many as fit the width (a label needs ~64 px)
    readonly property var ticks: {
        const ms = tMax * 1000, fit = Math.max(2, Math.floor((width - padL - padR) / 64))
        const step = [10, 25, 50, 100, 200, 250, 500, 1000, 2000, 5000].find(s => ms / s <= fit) || 5000
        return Array.from({ length: Math.floor((ms + 0.001) / step) + 1 }, (_, i) => i * step)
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
            const w = width, h = height
            g.lineWidth = 1

            // the time grid
            for (const t of root.ticks) {
                const x = root.px(t / 1000)
                g.strokeStyle = Colors.outline_variant
                g.globalAlpha = 0.6
                g.beginPath(); g.moveTo(x, root.padT); g.lineTo(x, h - root.padB); g.stroke()
                g.globalAlpha = 1
            }
            // from and to
            for (const v of [0, 1]) {
                g.strokeStyle = Colors.outline_variant
                g.beginPath(); g.moveTo(root.padL, root.py(v)); g.lineTo(w - root.padR, root.py(v)); g.stroke()
            }
            if (root.showSettle) {
                g.fillStyle = Colors.primary
                g.globalAlpha = 0.09
                g.fillRect(root.padL, root.py(1.01), w - root.padL - root.padR, root.py(0.99) - root.py(1.01))
                g.globalAlpha = 1
            }

            function line(r, dashed, colour, width) {
                if (!r) return
                g.save()
                g.beginPath(); g.rect(root.padL, 0, w - root.padL - root.padR, h); g.clip()
                g.strokeStyle = colour
                g.lineWidth = width
                g.lineJoin = "round"
                g.lineCap = "round"
                if (dashed) g.setLineDash([4, 4])
                g.beginPath()
                const pts = r.pts, n = pts.length, every = Math.max(1, Math.floor(n / 600))
                for (let i = 0; i < n; i += every) {
                    const x = root.px(pts[i][0]), y = root.py(pts[i][1])
                    if (i === 0) g.moveTo(x, y); else g.lineTo(x, y)
                }
                const last = pts[n - 1]
                g.lineTo(root.px(last[0]), root.py(last[1]))
                g.lineTo(w - root.padR, root.py(1))
                g.stroke()
                g.restore()
            }
            line(root.ghost, true, Colors.on_surface_variant, 1.5)
            line(root.run, false, Colors.primary, 3)

            if (root.showSettle && root.run) {
                const sx = root.px(root.run.settle)
                g.strokeStyle = Colors.primary
                g.setLineDash([2, 3])
                g.beginPath(); g.moveTo(sx, root.padT); g.lineTo(sx, h - root.padB); g.stroke()
                g.setLineDash([])
            }
        }
    }

    // the words on it: the times (the unit only on the last one), from and to, and where it settles
    Repeater {
        model: root.ticks
        SmoothText {
            required property int index
            required property real modelData
            x: Math.min(Math.max(root.px(modelData / 1000), 22), root.width - 26) - width / 2
            y: root.height - root.padB + 6
            text: index === root.ticks.length - 1 ? modelData + " ms" : modelData
            font.family: Look.mono
            font.pixelSize: 11
            color: Colors.on_surface_variant
        }
    }
    Repeater {
        model: ["from", "to"]
        SmoothText {
            required property int index
            required property string modelData
            x: root.padL - 8 - width
            y: root.py(index) - height / 2
            text: modelData
            font.family: Look.mono
            font.pixelSize: 11
            color: Colors.on_surface_variant
        }
    }
    SmoothText {
        visible: root.showSettle && !!root.run
        readonly property real at: root.run ? root.px(root.run.settle) : 0
        x: at > root.width - 80 ? at - 6 - width : at + 6
        y: root.padT + 1
        text: root.run ? Look.ms(root.run.settle) : ""
        font.family: Look.mono
        font.pixelSize: 11
        font.weight: 600
        color: Colors.primary
    }

    // the dot riding the curve while a preview plays
    Rectangle {
        visible: root.playhead >= 0 && !!root.run
        readonly property real t: Math.min(root.playhead, root.tMax)
        width: 12
        height: 12
        radius: 6
        x: root.px(t) - 6
        y: root.py(root.run ? C.valueAt(root.run, t) : 0) - 6
        color: Colors.tertiary
        border.width: 3
        border.color: Colors.surface_container
    }

    function repaint() { canvas.requestPaint() }
    onRunChanged: repaint()
    onGhostChanged: repaint()
    onWidthChanged: repaint()
    onHeightChanged: repaint()
    onShowSettleChanged: repaint()
    onSpanChanged: repaint()
}
