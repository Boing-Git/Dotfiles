import QtQuick
import "../../theme"

// M3E's switch (m3e-ui skill, switch.ts): a 52 × 32 track; off: surface_container_highest with a
// 2 px outline and a 16 px outline-coloured handle; on: primary with a 24 px on_primary handle
// holding a check; 28 px while pressed; a 40 px state layer round the handle.
Squircle {
    id: root

    property bool checked: false
    signal toggled()

    // the keys (core/keynav.js): Tab and the arrows reach it, Enter / Space work it
    activeFocusOnTab: true
    function activate() { Sounds.play(checked ? "off" : "on"); root.toggled() }
    FocusRing {}

    width: 52
    height: 32
    radius: 16
    antialiasing: true
    color: checked ? Vars.tColorSelected(Theme.primary) : Theme.part(Theme.surface_container_highest)
    border.width: checked ? 0 : 2
    border.color: Theme.outline
    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

    readonly property real knob: area.pressed ? 28 : checked ? 24 : 16

    // the state layer, round the handle
    Rectangle {
        width: 40; height: 40; radius: 20
        x: handle.x + handle.width / 2 - 20
        anchors.verticalCenter: parent.verticalCenter
        color: root.checked ? Theme.primary : Theme.on_surface
        opacity: area.pressed ? 0.10 : area.containsMouse ? 0.08 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    }

    Rectangle {
        id: handle
        antialiasing: true
        width: root.knob
        height: width
        radius: width / 2
        color: root.checked ? Theme.on_primary : Theme.outline
        anchors.verticalCenter: parent.verticalCenter
        // the handle's middle sits 16 px in from its end
        x: (root.checked ? root.width - 16 : 16) - width / 2
        Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        SymbolIcon {
            anchors.centerIn: parent
            scale: root.checked && !area.pressed ? 1 : 0
            visible: scale > 0.01
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
            text: "check"
            size: 16
            color: Theme.on_primary_container
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }
}
