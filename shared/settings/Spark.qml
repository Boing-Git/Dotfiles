import QtQuick

// A curve's shape in a few pixels, for lists: the move over its own length, with the
// target line, so overshoot and bounce read at a glance. Dim when `muted`.
Canvas {
    id: root
    property var run: null
    property bool muted: false
    implicitWidth: 56
    implicitHeight: 24
    renderStrategy: Canvas.Cooperative
    opacity: 0              // (a canvas is black until it's drawn)
    onPainted: opacity = 1
    onRunChanged: requestPaint()
    // (a new theme)
    Connections { target: Colors; function onPrimaryChanged() { root.requestPaint() } function onSurfaceChanged() { root.requestPaint() } }
    onMutedChanged: requestPaint()
    onPaint: {
        const g = getContext("2d")
        g.reset()
        if (!run) return
        const top = Math.max(1.15, 1 + run.overshoot + 0.05), bot = Math.min(-0.05, -(run.undershoot || 0) - 0.05)
        const Y = v => 2 + (top - v) / (top - bot) * (height - 4)
        g.strokeStyle = Colors.outline_variant
        g.lineWidth = 1
        g.beginPath(); g.moveTo(0, Y(1)); g.lineTo(width, Y(1)); g.stroke()
        g.strokeStyle = muted ? Colors.outline : Colors.primary
        g.lineWidth = 2
        g.lineJoin = "round"
        g.beginPath()
        const pts = run.pts, n = pts.length, every = Math.max(1, Math.floor(n / 80)), d = Math.max(0.001, run.duration)
        for (let i = 0; i < n; i += every) {
            const x = 1 + pts[i][0] / d * (width - 2), y = Y(pts[i][1])
            if (i === 0) g.moveTo(x, y); else g.lineTo(x, y)
        }
        g.lineTo(width - 1, Y(1))
        g.stroke()
    }
}
