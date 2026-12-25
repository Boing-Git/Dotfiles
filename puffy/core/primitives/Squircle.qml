import QtQuick
import "../../theme"

// A box with squircle corners: the one shape every rounded part of Puffy is drawn with, so the corner
// curve setting (Settings app → Puffy → Theme) reaches all of them. It goes where a Rectangle would,
// by the same names: color, radius (or one per corner), border.width, border.color.
Item {
    id: root

    component Border: QtObject {
        property real width: 0
        property color color: "black"
    }

    property color color: "white"
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    readonly property Border border: Border {}
    property real power: Vars.cornerPower   // 2 is a circle's arc, more is squarer

    // the screen's edge it sits flush on ("left", "right", "top", "bottom"): its sides curve out
    // into that edge by attachRadius, in one outline with the box, so a translucent one has no seam
    property string attachEdge: ""
    property real attachRadius: 0
    // everything round the box instead of the box itself (the rounded screen, ScreenFrame)
    property bool hollow: false

    // the outline as the shaders take it (squircle.glsl)
    readonly property size outlineSize: Qt.size(width, height)
    readonly property vector4d outlineRadii: Qt.vector4d(topLeftRadius, topRightRadius, bottomRightRadius, bottomLeftRadius)
    readonly property vector2d outlineEdge: Qt.vector2d(attachEdge === "right" ? 1 : attachEdge === "left" ? -1 : 0, attachEdge === "bottom" ? 1 : attachEdge === "top" ? -1 : 0)
    // false while something else draws it (SquircleMask's glass)
    property bool flat: true

    ShaderEffect {
        anchors.fill: parent
        anchors.margins: -reach
        visible: root.flat && (root.color.a > 0 || stroked)
        fragmentShader: Qt.resolvedUrl("../../theme/shaders/squircle.frag.qsb")
        onStatusChanged: if (status === ShaderEffect.Error) console.warn("Squircle:", log)

        readonly property bool stroked: root.border.width > 0 && root.border.color.a > 0
        readonly property real power: Math.max(2, root.power)
        readonly property size size: root.outlineSize
        readonly property vector4d radii: root.outlineRadii
        readonly property vector2d edge: root.outlineEdge
        readonly property real flare: root.attachEdge === "" ? 0 : root.attachRadius
        readonly property real hollow: root.hollow ? 1 : 0
        readonly property real reach: Math.ceil(flare) + 1   // (1 px more: room for a smooth edge)
        readonly property real line: root.border.width
        readonly property color fill: root.color
        readonly property color stroke: stroked ? root.border.color : root.color
    }
}
