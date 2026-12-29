import QtQuick
import "../../theme"

// A small surface that opens out of a point (a menu, a tray icon's menu, a dialog beside its widget) and goes back into
// it. Its container is there first; what it holds stands in it on a PanelFade (ux-expert laws 9 and 13).
Item {
    id: unfold
    property bool open: false
    property point from: Qt.point(0, 0)        // where it comes out of, in its own coordinates
    readonly property bool up: opacity > 0     // still to be seen
    property real grown: open ? 1 : 0.6

    opacity: open ? 1 : 0
    visible: up
    transform: Scale {
        origin.x: Math.max(0, Math.min(unfold.width, unfold.from.x))
        origin.y: Math.max(0, Math.min(unfold.height, unfold.from.y))
        xScale: Vars.reduceMotion ? 1 : unfold.grown
        yScale: xScale
    }
    Behavior on grown {
        id: growing
        SequentialAnimation {
            PauseAnimation { duration: growing.targetValue === 1 ? 0 : Vars.panelEmpties }
            NumberAnimation { duration: growing.targetValue === 1 ? Vars.animationDuration : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: growing.targetValue === 1 ? Vars.customExpressiveSpatialSlow : Vars.customEmphasizedAccelerate }
        }
    }
    Behavior on opacity {
        id: showing
        SequentialAnimation {
            PauseAnimation { duration: showing.targetValue === 1 ? 0 : Vars.panelEmpties }
            NumberAnimation { duration: showing.targetValue === 1 ? 80 : 120; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
        }
    }
}
