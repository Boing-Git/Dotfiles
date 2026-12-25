import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import ".."

PanelWindow {
    id: frameWindow
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Top
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false

    visible: Vars.panelStyle === "Attached" && !gameMode
    mask: Region {}

    Item {
        id: rootContainer
        anchors.fill: parent
        opacity: 0.0
        Component.onCompleted: layerEntranceAnim.start()
        NumberAnimation {
            id: layerEntranceAnim
            target: rootContainer
            property: "opacity"
            to: 1.0
            duration: 800
            easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard
        }

        Squircle {
            anchors.fill: parent
            hollow: true
            radius: Vars.radiusExtraLarge
            color: Vars.tColor(Theme.surface, Vars.panelOpacity)
        }
    }
}
