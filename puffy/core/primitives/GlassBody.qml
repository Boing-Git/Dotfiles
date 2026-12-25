import QtQuick
import "../../theme"

// A panel's liquid glass (SquircleMask draws one instead of its flat colour): what is behind it on the screen,
// bent by a bevelled rim, frosted and lit, with the panel's colour in it and a soft shadow round it. Its settings
// are every shell's (Shared.qml, Settings app → All shells → Liquid glass).
ShaderEffect {
    id: root
    required property Item panel   // the shape it fills: a SquircleMask
    required property Item scene   // what is behind it: its window's GlassScene
    readonly property bool ready: status !== ShaderEffect.Error

    x: -reach
    y: -reach
    width: panel.width + 2 * reach
    height: panel.height + 2 * reach
    visible: ready && present > 0
    vertexShader: Qt.resolvedUrl("../../theme/shaders/puffyglass.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../../theme/shaders/puffyglass.frag.qsb")
    onStatusChanged: if (status === ShaderEffect.Error) console.warn("GlassBody:", log)

    // ── under the pointer ── brighter; pressed, its bevel flattens and its shadow spreads (Dial-E's Button glass)
    property real lit: panel.hovered && !panel.pressed ? 1 : 0
    property real sunk: panel.pressed ? 1 : 0
    Behavior on lit { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on sunk { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

    // ── what goes to the shader (puffyglass.glsl), by name ──
    readonly property Item sharp: scene.sharp
    readonly property Item soft: scene.soft
    readonly property real up: GraphicsInfo.api === GraphicsInfo.Vulkan ? -1 : 1
    readonly property size window: Qt.size(Math.max(1, scene.width), Math.max(1, scene.height))

    readonly property size size: panel.outlineSize
    readonly property vector4d radii: panel.outlineRadii
    readonly property vector2d edge: panel.outlineEdge
    readonly property real power: Math.max(2, panel.power)
    readonly property real flare: panel.attachEdge === "" ? 0 : panel.attachRadius
    readonly property real hollow: panel.hollow ? 1 : 0
    // (room for the flares, and for the shadow until it can't be seen)
    readonly property real reach: Math.ceil(flare + (shade > 0 ? 2.4 * spread + Math.abs(drop) : 0)) + 2

    // a panel that closes fades its colour away, and its glass goes with that
    readonly property real present: Vars.panelOpacity > 0 ? Math.min(1, panel.color.a / Vars.panelOpacity) : 1
    readonly property vector4d tint: Qt.vector4d(panel.color.r, panel.color.g, panel.color.b, Vars.panelOpacity * Shared.glassTint)
    readonly property vector2d readable: Shared.glassLight(Theme.on_surface_variant)   // (the quieter words)

    readonly property real bend: Shared.glassBend * 2
    readonly property real fringe: Shared.glassChroma
    readonly property real rim: Shared.glassEdge
    readonly property real specular: Shared.glassSpecular
    readonly property real fresnel: Shared.glassFresnel
    readonly property real grain: Shared.glassDistortion
    readonly property real bevel: Shared.glassDepth * (1 - 0.2 * sunk)
    readonly property real dome: Shared.glassBevel === "dome" ? 1 : 0
    readonly property real cover: Shared.glassOpacity
    readonly property real vivid: Shared.glassSaturation
    readonly property real cool: Shared.glassCool
    readonly property real bright: Shared.glassBrightness + 0.2 * lit
    readonly property real shade: panel.hollow ? 0 : Shared.glassShadow
    readonly property real spread: Math.max(1, Shared.glassShadowSpread * (1 + 0.2 * sunk))
    readonly property real drop: Shared.glassShadowDrop
}
