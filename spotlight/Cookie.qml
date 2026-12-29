import QtQuick
import QtQuick.Shapes
import "motion.js" as Motion

// An M3E cookie: a circle with soft waves round it, one shape per type of item. It turns slowly while
// `turning`, and rolls from one shape into the next when `kind` changes.
//   Cookie { width: 52; height: 52; kind: "Setting"; color: Colors.primary; turning: bar.open }
Item {
    id: root

    property string kind: "App"
    property color color: "transparent"
    property bool turning: false
    property int lap: 18000                 // ms once round

    // the design's own: how many waves, and how deep
    readonly property var shapes: ({ App: [9, 0.07], Setting: [6, 0.1], Control: [12, 0.06], Wallpaper: [4, 0.14], Round: [9, 0] })
    readonly property int detail: 96
    function radii(name) {
        const [n, a] = shapes[name] || shapes.App, out = []
        for (let i = 0; i < detail; i++) out.push((1 + a * Math.cos(n * i / detail * 2 * Math.PI)) / (1 + a))
        return out
    }

    // every shape is measured at the same angles, so any two blend point by point; a new one halfway
    // through a morph goes on from the outline as it is
    property var _from: []
    property var _to: []
    SpringValue { id: morph; to: 1; value: 1; stiffness: Motion.springs.cookie.stiffness; dampingRatio: Motion.springs.cookie.dampingRatio; epsilon: 0.002 }
    onKindChanged: {
        const t = morph.value
        _from = _to.length ? _to.map((b, i) => _from[i] + (b - _from[i]) * t) : radii(kind)
        _to = radii(kind)
        morph.snap(0)
        morph.start()
    }
    Component.onCompleted: { _to = radii(kind); _from = _to }

    readonly property var outline: {
        const t = morph.value, w = width / 2, h = height / 2, out = []
        for (let i = 0; i <= _to.length && _to.length; i++) {
            const k = i % _to.length, a = k / _to.length * 2 * Math.PI, r = _from[k] + (_to[k] - _from[k]) * t
            out.push(Qt.point(w + w * r * Math.cos(a), h + h * r * Math.sin(a)))
        }
        return out
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.color
            PathPolyline { path: root.outline }
        }
        NumberAnimation on rotation {
            from: 0; to: 360
            duration: root.lap
            loops: Animation.Infinite
            running: true
            paused: !root.turning || !root.visible || Shared.reduceMotion
        }
    }
}
