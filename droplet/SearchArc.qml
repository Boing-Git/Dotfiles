import QtQuick
import QtQuick.Shapes

// The search bar of the circles on offer: M3E's search bar (a full-round surface band, the
// search symbol leading, the hint or what's typed after it) bent along an arc just outside the
// fan, round (cx, cy) at `radius` from angle a0 (radians) over `sweep` (signed). shell.qml lays
// it out at every bloom; typing anywhere fills it. The words run along the arc whichever way
// reads left to right (top to bottom where the arc stands upright).
Item {
    id: root

    property real cx: 0
    property real cy: 0
    property real radius: 300
    property real a0: 0
    property real sweep: 1
    property bool shown: false
    property string query: ""
    property string hint: "Type to search"
    property bool secret: false

    readonly property real band: 44
    readonly property real pad: 18
    readonly property real iconSize: 22
    readonly property real gap: 10

    anchors.fill: parent
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 180 } }

    // which way the words go: +1 the way the sweep grows, -1 back from its far end
    readonly property real mid: a0 + sweep / 2
    readonly property real fwd: (sweep >= 0 ? 1 : -1)
    readonly property real tan: mid + fwd * Math.PI / 2
    readonly property real dir: Math.cos(tan) > 0.3 || (Math.abs(Math.cos(tan)) <= 0.3 && Math.sin(tan) > 0) ? fwd : -fwd
    readonly property real start: dir === fwd ? a0 : a0 + sweep
    readonly property real arcLength: Math.abs(sweep) * radius

    // the point `u` px along from where the words start, and the way the words run there (deg)
    function pointAt(u) {
        const a = start + dir * u / radius
        return Qt.point(cx + radius * Math.cos(a), cy + radius * Math.sin(a))
    }
    function angleAt(u) { return (start + dir * u / radius + dir * Math.PI / 2) * 180 / Math.PI }

    // what it says: the typed text (dots for a password), else the hint; only its end when
    // it is longer than the band
    readonly property bool typed: query !== ""
    readonly property string full: typed ? (secret ? "•".repeat(query.length) : query) : hint
    readonly property real room: arcLength - pad * 2 - iconSize - gap - 4
    readonly property string said: {
        let t = full
        while (t.length > 1 && fm.advanceWidth(t) > room) t = t.slice(1)
        return t
    }
    FontMetrics { id: fm; font.pixelSize: 14; font.weight: 600 }

    // the band, drawing itself from where the words start
    property real reveal: shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Colors.surface_container_high
            strokeWidth: root.band
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: root.cx; centerY: root.cy
                radiusX: root.radius; radiusY: root.radius
                startAngle: root.start * 180 / Math.PI
                sweepAngle: root.dir * Math.max(0.001, root.arcLength * root.reveal) / root.radius * 180 / Math.PI
            }
        }
    }

    SymbolIcon {
        readonly property point p: root.pointAt(root.pad + root.iconSize / 2)
        x: p.x - width / 2
        y: p.y - height / 2
        rotation: root.angleAt(root.pad + root.iconSize / 2)
        text: "search"
        size: root.iconSize
        color: Colors.on_surface
        opacity: root.reveal
    }

    // the words, a letter at a time along the arc
    Repeater {
        model: root.said.length
        SmoothText {
            required property int index
            readonly property string ch: root.said.charAt(index)
            readonly property real u: root.pad + root.iconSize + root.gap + fm.advanceWidth(root.said.slice(0, index)) + fm.advanceWidth(ch) / 2
            readonly property point p: root.pointAt(u)
            x: p.x - width / 2
            y: p.y - height / 2
            rotation: root.angleAt(u)
            text: ch
            font: fm.font
            color: root.typed ? Colors.on_surface : Colors.on_surface_variant
            opacity: root.reveal
        }
    }

    // the caret, after what's typed
    Rectangle {
        readonly property real u: root.pad + root.iconSize + root.gap + (root.typed ? fm.advanceWidth(root.said) + 2 : -4)
        readonly property point p: root.pointAt(u)
        width: 2
        height: 20
        radius: 1
        x: p.x - width / 2
        y: p.y - height / 2
        rotation: root.angleAt(u)
        antialiasing: true
        color: Colors.primary
        visible: root.shown
        SequentialAnimation on opacity {
            running: root.shown
            loops: Animation.Infinite
            NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutQuad }
            NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutQuad }
        }
    }
}
