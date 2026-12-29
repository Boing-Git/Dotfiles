import QtQuick
import Quickshell
import Quickshell.Wayland

// Droplet's Liquid Glass (Settings app → All shells → Shell style): everything of a window that is made of liquid, as one
// body of glass that bends what is on the screen behind it, with a lit rim and a soft shadow.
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

    // whether there is glass at all (Shell style; game mode has none)
    readonly property bool on: Settings.liquid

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
    //   "quiet"    on offer (Settings → Circle colours)     "quiet2"   tertiary container
    //   "neutral"  a surface: cards, the search bar
    //   "active"   connected (primary)                      "done"     tertiary
    function paint(kind) {
        return Qt.rgba(kind === "active" || kind === "done" ? 1 : 0, kind === "quiet2" || kind === "done" ? 1 : 0, kind === "neutral" ? 1 : 0, 1)
    }

    // ── its colours ── each: the colour in the glass, and how light what's seen through it may be
    // for the words on it to read (Shared.glassLight)
    function tint(c, amount) { return Qt.vector4d(c.r, c.g, c.b, amount) }
    readonly property string tone: Settings.circleColors === "kind" ? "secondary" : Settings.circleColors
    readonly property color quietFill: tone === "surface" ? Colors.surface_container_highest : Colors[tone + "_container"]
    readonly property color quietInk: tone === "surface" ? Colors.on_surface : Colors["on_" + tone + "_container"]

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
                captureSource: root.clear && body.QsWindow.window ? body.QsWindow.window.screen : null
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent) body.copied = true
            }
            ShaderEffectSource { id: behindTexture; visible: false; sourceItem: screenCopy; hideSource: true }

            Soften { id: behindSoft; anchors.fill: parent; source: behindTexture; sigma: Math.max(1, root.frostSigma * Settings.glassFrost); shrink: 2 }
            Soften { id: shapesSoft; anchors.fill: parent; source: shapesTexture; sigma: root.sigma; shrink: 2 }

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
                readonly property real bend: 48 * Settings.glassBend
                readonly property real fringe: 0.12
                readonly property real frost: Math.min(1, Settings.glassFrost * 20)
                readonly property real seen: body.copied && root.clear ? 1 : 0
                readonly property real shade: 0.26
                readonly property vector4d veil: root.tint(Colors.scrim, root.dim * 0.6)

                readonly property real t: Settings.glassTint
                readonly property vector4d quiet: root.tint(root.quietFill, t)
                readonly property vector4d quiet2: root.tint(Colors.tertiary_container, t)
                readonly property vector4d neutral: root.tint(Colors.surface_container, Math.min(1, t + 0.15))
                // (what's connected stays plainly the accent, however clear the rest is)
                readonly property vector4d joined: root.tint(Colors.primary, 0.6 + 0.4 * t)
                readonly property vector4d joined2: root.tint(Colors.tertiary, 0.6 + 0.4 * t)
                readonly property vector2d quietLight: Shared.glassLight(root.quietInk)
                readonly property vector2d quiet2Light: Shared.glassLight(Colors.on_tertiary_container)
                readonly property vector2d neutralLight: Shared.glassLight(Colors.on_surface_variant)
                readonly property vector2d joinedLight: Shared.glassLight(Colors.on_primary)
                readonly property vector2d joined2Light: Shared.glassLight(Colors.on_tertiary)
            }
        }
    }
}
