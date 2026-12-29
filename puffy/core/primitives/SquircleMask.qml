import QtQuick
import Quickshell
import "../../theme"

// A panel's shape: a Squircle whose corners glide when they change (the pill opening into a panel, the
// pill moved to another edge).
Squircle {
    id: root
    // one of the panels at the pill's place: flush with the screen's edge, it curves out into it
    property bool docked: false

    color: "black"
    attachEdge: docked ? Vars.attachEdge : ""
    attachRadius: Math.min(Vars.radiusExtraLarge, width / 2, height / 2)

    // it is liquid glass instead of a flat colour while its window's GlassScene is on: the panels, and the
    // desktop widgets' cards. Its window has a GlassScene for it to see through
    property bool glass: docked
    // (glass answers the pointer: the pill sets these)
    property bool hovered: false
    property bool pressed: false
    readonly property Item glassScene: { const scene = glass ? QsWindow.window?.glassScene ?? null : null; return scene && scene.on ? scene : null }
    flat: !body.item?.ready
    Loader {
        id: body
        active: !!root.glassScene && root.glassScene.ready
        sourceComponent: GlassBody { panel: root; scene: root.glassScene }
    }

    Behavior on topLeftRadius { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on topRightRadius { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on bottomLeftRadius { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on bottomRightRadius { enabled: !Vars.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
}
