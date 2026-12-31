import QtQuick
import ".."
import "../theme"
import "primitives" as Primitives

// What opens at the clock pill's place: it grows out of the pill and goes back into it (ux-expert laws 9 and 13). The
// panel first, empty; what it holds (`inside`, its opacity on Primitives.PanelFade) once it has reached its size, and out
// again before it closes. While another one opens it takes that one's size, so the two read as one panel (MorphState).
Primitives.SquircleMask {
    id: panel
    property bool open: false
    property real openWidth: 0
    property real openHeight: 0
    property real openRadius: Vars.radiusExtraLarge
    property Item inside: null
    property bool centred: false   // in the middle of its window, for a shell without a pill
    property real margin: 0        // off the edge of a window that lies on the screen's
    // open, or still going back into the pill
    readonly property bool up: open || (MorphState.openCount === 0 && MorphState.activeItem === panel && MorphState.grown(panel))
    readonly property bool moving: wide.running || tall.running
    readonly property real corner: open ? openRadius : MorphState.anyExpanded ? MorphState.targetRadius : MorphState.pillRadius

    onOpenChanged: open ? MorphState.notifyOpened(openWidth, openHeight, openRadius, panel) : MorphState.notifyClosed()

    // (its monitor unplugged while it's open: the pill would stay counted as open for good)
    Component.onDestruction: if (open) MorphState.notifyClosed()

    function resized() { if (open) MorphState.updateDimensions(openWidth, openHeight, openRadius) }
    onOpenWidthChanged: resized()
    onOpenHeightChanged: resized()

    docked: !centred
    glass: true
    // one expression per axis (not anchors), so a change of the pill's edge can't leave it on two edges at once
    x: centred ? (parent.width - width) / 2 : Vars.pillPosition === "Left" ? margin : Vars.pillPosition === "Right" ? parent.width - width - margin : (parent.width - width) / 2
    y: centred ? (parent.height - height) / 2 : Vars.pillPosition === "Bottom" ? parent.height - height - margin : Vars.pillPosition === "Left" || Vars.pillPosition === "Right" ? (parent.height - height) / 2 : margin
    width: open ? openWidth : MorphState.anyExpanded ? MorphState.targetWidth : MorphState.pillWidth
    height: open ? openHeight : MorphState.anyExpanded ? MorphState.targetHeight : MorphState.pillHeight
    topLeftRadius: centred ? corner : Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, corner)
    topRightRadius: centred ? corner : Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, corner)
    bottomLeftRadius: centred ? corner : Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, corner)
    bottomRightRadius: centred ? corner : Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, corner)
    color: Vars.tColorActive(up, Theme.panel, Vars.panelOpacity)
    opacity: up || (inside && inside.opacity > 0) ? 1 : 0

    // (back to the pill's size: only when what it held has gone)
    Behavior on width {
        id: onWidth
        enabled: !Vars.gameMode
        SequentialAnimation {
            id: wide
            PauseAnimation { duration: onWidth.targetValue === MorphState.pillWidth ? Vars.panelEmpties : 0 }
            NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow }
        }
    }
    Behavior on height {
        id: onHeight
        enabled: !Vars.gameMode
        SequentialAnimation {
            id: tall
            PauseAnimation { duration: onHeight.targetValue === MorphState.pillHeight ? Vars.panelEmpties : 0 }
            NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow }
        }
    }
}
