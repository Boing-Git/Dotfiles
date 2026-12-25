import QtQuick

// `source` (a texture: a ShaderEffectSource) blurred by `sigma` px, at 1 / `shrink` of its size, as another
// one (`texture`): Droplet's Glass.qml and Puffy's GlassScene.qml. Shrunk a lot, give the source mipmaps.
Item {
    id: blur
    property Item source: null
    property real sigma: 8
    property int shrink: 2
    readonly property alias texture: down
    readonly property size small: Qt.size(Math.max(1, Math.round(width / shrink)), Math.max(1, Math.round(height / shrink)))
    ShaderEffect {
        id: acrossPass
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/soften.frag.qsb")
        readonly property Item source: blur.source
        readonly property vector2d along: Qt.vector2d(blur.sigma / 2 / Math.max(1, blur.width), 0)
    }
    ShaderEffectSource { id: across; visible: false; sourceItem: acrossPass; hideSource: true; textureSize: blur.small }
    ShaderEffect {
        id: downPass
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/soften.frag.qsb")
        readonly property Item source: across
        readonly property vector2d along: Qt.vector2d(0, blur.sigma / 2 / Math.max(1, blur.height))
    }
    ShaderEffectSource { id: down; visible: false; sourceItem: downPass; hideSource: true; textureSize: blur.small }
}
