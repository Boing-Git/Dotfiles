import QtQuick
import Quickshell
import "../.."
import "../../theme"

// Liquid glass in any outline (the desktop clock's face), where GlassBody's is a box: Droplet's shader, which
// reads the shape from a picture of it, over what the window's GlassScene sees. Its settings are every shell's
// (Shared.qml, Settings app → All shells → Liquid glass).
Item {
    id: root
    required property Item scene   // its window's GlassScene
    property point place           // where it is in that window
    property string path           // the outline, on a 0..100 grid
    property real grown: 1         // its size, 1: all of it
    readonly property bool ready: glass.status !== ShaderEffect.Error

    readonly property int room: 32   // for the shadow, px

    // the piece of a window-sized picture that is behind it
    component Part: Item {
        property Item source
        anchors.fill: parent
        clip: true
        ShaderEffect {
            x: root.room - root.place.x
            y: root.room - root.place.y
            width: root.scene.width
            height: root.scene.height
            readonly property Item source: parent.source
        }
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: -root.room

        Item {
            id: outline
            anchors.fill: parent
            Image {
                anchors.centerIn: parent
                width: root.width
                height: root.height
                scale: root.grown
                sourceSize: Qt.size(width, height)
                // (blue: the shader's plain surface)
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + root.path + "' fill='rgb(0,0,255)'/></svg>"
            }
        }
        ShaderEffectSource { id: shapesTexture; visible: false; sourceItem: outline; hideSource: true }
        Soften { id: shapesSoft; anchors.fill: parent; source: shapesTexture; sigma: glass.sigma; shrink: 2 }
        Part { id: behindPart; source: root.scene.sharp }
        Part { id: softPart; source: root.scene.soft }
        ShaderEffectSource { id: behindTexture; visible: false; sourceItem: behindPart; hideSource: true }
        ShaderEffectSource { id: softTexture; visible: false; sourceItem: softPart; hideSource: true }

        ShaderEffect {
            id: glass
            anchors.fill: parent
            opacity: Shared.glassOpacity
            fragmentShader: Qt.resolvedUrl("../../theme/shaders/dropglass.frag.qsb")
            onStatusChanged: if (status === ShaderEffect.Error) console.warn("ShapeGlass:", log)

            readonly property Item shapes: shapesTexture
            readonly property Item soft: shapesSoft.texture
            readonly property Item behind: behindTexture
            readonly property Item behindSoft: softTexture

            readonly property size size: Qt.size(Math.max(1, width), Math.max(1, height))
            // (the shader reads how deep a point lies from the blurred shape: right up to 2 sigma in. A deeper bevel, or a
            // wider blur in 8 bits, is only noise, which the glass shows as dents)
            readonly property real sigma: Math.max(2, bevel * 0.5)
            readonly property real bevel: Math.max(1, Math.min(24, Shared.glassDepth))
            readonly property real bend: 48 * Shared.glassBend
            readonly property real fringe: Shared.glassChroma * 2
            readonly property real frost: 1   // (the scene's soft picture is as frosted as the setting has it)
            readonly property real seen: 1
            readonly property real shade: Shared.glassShadow
            readonly property vector4d veil: Qt.vector4d(0, 0, 0, 0)

            readonly property vector4d neutral: Qt.vector4d(Theme.surface_container_high.r, Theme.surface_container_high.g, Theme.surface_container_high.b, Vars.panelOpacity * Shared.glassTint)
            readonly property vector2d neutralLight: Shared.glassLight(Theme.on_surface_variant)
            // (its other tones: Droplet's drops, none here)
            readonly property vector4d quiet: neutral
            readonly property vector4d quiet2: neutral
            readonly property vector4d joined: neutral
            readonly property vector4d joined2: neutral
            readonly property vector2d quietLight: neutralLight
            readonly property vector2d quiet2Light: neutralLight
            readonly property vector2d joinedLight: neutralLight
            readonly property vector2d joined2Light: neutralLight
        }
    }
}
