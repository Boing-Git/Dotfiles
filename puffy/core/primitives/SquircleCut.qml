import QtQuick
import "../../theme"

// Cuts what an item draws to squircle corners, as Squircle draws them (a picture, a tile of a list):
//   layer.enabled: true
//   layer.effect: SquircleCut { radius: 12 }
ShaderEffect {
    id: root
    property var source   // the item's layer, handed over by Qt
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    readonly property real power: Math.max(2, Vars.cornerPower)
    readonly property size size: Qt.size(width, height)
    readonly property vector4d radii: Qt.vector4d(topLeftRadius, topRightRadius, bottomRightRadius, bottomLeftRadius)
    readonly property vector2d edge: Qt.vector2d(0, 0)
    readonly property real flare: 0
    readonly property real hollow: 0
    fragmentShader: Qt.resolvedUrl("../../theme/shaders/squirclecut.frag.qsb")
    onStatusChanged: if (status === ShaderEffect.Error) console.warn("SquircleCut:", log)
}
