import QtQuick
import Quickshell
import Quickshell.Wayland

// Liquid Glass as the shells draw it themselves: everything of a window that is made of liquid, as one
// body of glass that bends what is on the screen behind it, with a lit rim and a soft shadow. Droplet
// is made of it (droplet/Glass.qml hands in its settings), and both plain lock screens' fields are.
//
// What is glass is drawn into `shapes` (window-sized) instead of where it would be, in paint(kind)
// instead of its colour: the drops (Bubble), their necks and threads (Goo), the sliders' tracks, the
// search bar, and cards (GlassBox). The shader (shared/shaders/dropglass.frag) makes them one
// surface: a drop and its neck have no seam between them. What sits on the glass (symbols, words,
// covers) is drawn over this item, as ever.
//
// A window can't see what is under it, so the screen is copied once as something comes out
// (`awake`), before it's there to be copied too. The copy stands still: a video under the glass
// doesn't play on in it.
Item {
    id: root

    // whether there is glass at all
    property bool on: true

    // the colours by role (the shell's Colors or Theme), and what is on offer: its colour, and its words'
    required property var palette
    property color quietFill: palette.surface_container_highest
    property color quietInk: palette.on_surface

    // 0..1: how much of its own colour is in it, how blurred what's behind is, how far the rim bends it
    property real tintBy: 0.35
    property real frostBy: 0.35
    property real bendBy: 0.6

    // what it lies on, where the screen can't be copied (a lock screen's picture); null: the screen
    property Item backdrop: null

    // something is out: only then is the screen copied and the glass drawn
    property bool awake: true

    // how dark the screen behind is dimmed (0..1)
    property real dim: 0

    readonly property alias shapes: scene

    // false: only coloured, with no picture of the screen in it (one taken now would be of something moving)
    property bool clear: true

    // ── settings ── px: how far in the glass is rounded, how far the shapes are blurred to find
    // that, and how far what's behind is at the most frosted
    readonly property real bevel: 20
    readonly property real sigma: 8
    readonly property real frostSigma: 20

    // what a shape is drawn in, for the shader to turn into a colour of glass:
    //   "quiet"    on offer                                "quiet2"   tertiary container
    //   "neutral"  a surface: cards, the search bar
    //   "active"   connected (primary)                      "done"     tertiary
    function paint(kind) {
        return Qt.rgba(kind === "active" || kind === "done" ? 1 : 0, kind === "quiet2" || kind === "done" ? 1 : 0, kind === "neutral" ? 1 : 0, 1)
    }

    // ── its colours ── each: the colour in the glass, and how light what's seen through it may be
    // for `ink` to read on it (4.5:1)
    function tint(c, amount) { return Qt.vector4d(c.r, c.g, c.b, amount) }
    function luminance(c) {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }
    function range(ink) {
        const l = luminance(ink)
        return l > 0.18 ? Qt.vector2d(0, (l + 0.05) / 4.6 - 0.05) : Qt.vector2d(Math.min(0.95, (l + 0.05) * 4.6 - 0.05), 1)
    }

    Item { id: scene; anchors.fill: parent }

    // (always there, so what's drawn into `shapes` is never seen as it is)
    ShaderEffectSource {
        id: shapesTexture
        visible: false
        sourceItem: scene
        hideSource: true
    }

    Loader {
        anchors.fill: parent
        active: root.on && root.awake && root.width > 0
        sourceComponent: Item {
            id: body

            // ── what's behind ──
            property bool copied: false
            ScreencopyView {
                id: screenCopy
                anchors.fill: parent
                captureSource: root.clear && !root.backdrop && body.QsWindow.window ? body.QsWindow.window.screen : null
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent) body.copied = true
            }
            ShaderEffectSource { id: behindTexture; visible: false; sourceItem: root.backdrop || screenCopy; hideSource: !root.backdrop }

            Soft { id: behindSoft; anchors.fill: parent; source: behindTexture; sigma: Math.max(1, root.frostSigma * root.frostBy); shrink: 2 }
            Soft { id: shapesSoft; anchors.fill: parent; source: shapesTexture; sigma: root.sigma; shrink: 2 }

            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("shaders/dropglass.frag.qsb")
                onStatusChanged: if (status === ShaderEffect.Error) console.warn("Glass:", log)

                readonly property Item shapes: shapesTexture
                readonly property Item soft: shapesSoft.texture
                readonly property Item behind: behindTexture
                readonly property Item behindSoft: behindSoft.texture

                readonly property size size: Qt.size(Math.max(1, width), Math.max(1, height))
                readonly property real sigma: root.sigma
                readonly property real bevel: root.bevel
                readonly property real bend: 48 * root.bendBy
                readonly property real fringe: 0.12
                readonly property real frost: Math.min(1, root.frostBy * 20)
                readonly property real seen: (body.copied || root.backdrop) && root.clear ? 1 : 0
                readonly property real shade: 0.26
                readonly property vector4d veil: root.tint(root.palette.scrim, root.dim * 0.6)

                readonly property real t: root.tintBy
                readonly property vector4d quiet: root.tint(root.quietFill, t)
                readonly property vector4d quiet2: root.tint(root.palette.tertiary_container, t)
                readonly property vector4d neutral: root.tint(root.palette.surface_container_high, Math.min(1, t + 0.15))
                // (what's connected stays plainly the accent, however clear the rest is)
                readonly property vector4d joined: root.tint(root.palette.primary, 0.6 + 0.4 * t)
                readonly property vector4d joined2: root.tint(root.palette.tertiary, 0.6 + 0.4 * t)
                readonly property vector2d quietLight: root.range(root.quietInk)
                readonly property vector2d quiet2Light: root.range(root.palette.on_tertiary_container)
                readonly property vector2d neutralLight: root.range(root.palette.on_surface_variant)
                readonly property vector2d joinedLight: root.range(root.palette.on_primary)
                readonly property vector2d joined2Light: root.range(root.palette.on_tertiary)
            }
        }
    }

    // `source` blurred by `sigma` px, at 1 / `shrink` of its size (`texture`)
    component Soft: Item {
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
}
