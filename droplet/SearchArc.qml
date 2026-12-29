import QtQuick
import QtQuick.Shapes

// The search bar of the circles on offer: M3's search bar to the token (a 56 px full-round band,
// the search symbol leading, the hint or what's typed after it in body large, 16 px between),
// bent along an arc just outside the fan, round (cx, cy) at `radius` from angle a0 (radians)
// over `sweep` (signed). shell.qml lays it out at every bloom; typing anywhere fills it. The
// words run along the arc whichever way reads left to right (top to bottom where the arc stands
// upright).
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
    // the window's glass (the Liquid Glass design: Glass.qml), or null
    property Item glass: null
    readonly property bool glassy: !!glass && glass.on

    readonly property real band: 56
    readonly property real pad: 16
    readonly property real iconSize: 24
    readonly property real gap: 16

    anchors.fill: parent
    opacity: out ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    // what is on it once it is all there, and gone before it goes
    readonly property bool out: shown || held > 0.02
    property real held: shown && reveal > 0.98 ? 1 : 0
    ContentFade on held {}

    // which way the words go: +1 the way the sweep grows, -1 back from its far end
    readonly property real mid: a0 + sweep / 2
    readonly property real fwd: (sweep >= 0 ? 1 : -1)
    readonly property real tan: mid + fwd * Math.PI / 2
    readonly property real dir: Math.cos(tan) > 0.3 || (Math.abs(Math.cos(tan)) <= 0.3 && Math.sin(tan) > 0) ? fwd : -fwd
    readonly property real start: dir === fwd ? a0 : a0 + sweep
    // the band from tip to tip (its round ends included)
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
    // (its font whole, family and all: every letter below takes it, in SmoothText's place)
    FontMetrics {
        id: fm
        font { family: Shared.textFont; pixelSize: 16; letterSpacing: 0.5; hintingPreference: Font.PreferNoHinting }
    }

    // the band, drawing itself from where the words start
    property real reveal: out ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    Shape {
        parent: root.glassy ? root.glass.shapes : root
        z: root.glassy ? -2 : -1      // (under the words, however often it moves)
        opacity: root.glassy ? root.opacity : 1
        visible: root.visible
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.glassy ? root.glass.paint("neutral") : Colors.surface_container
            strokeWidth: root.band
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: root.cx; centerY: root.cy
                radiusX: root.radius; radiusY: root.radius
                // (the line's round caps are the band's ends: it stops half a band short of each)
                startAngle: (root.start + root.dir * root.band / 2 / root.radius) * 180 / Math.PI
                sweepAngle: root.dir * Math.max(0.001, (root.arcLength - root.band) * root.reveal) / root.radius * 180 / Math.PI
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
        opacity: root.held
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
            opacity: root.held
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
        visible: root.shown && root.held > 0.9
        SequentialAnimation on opacity {
            running: root.shown
            loops: Animation.Infinite
            NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutQuad }
            NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutQuad }
        }
    }
}
