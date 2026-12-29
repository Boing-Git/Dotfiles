import QtQuick

// An M3 filter chip, to the token: 32 px, 8 px corners, label large. Unselected: outlined (1 px
// outline variant), the label on-surface-variant. Selected: secondary container, a check in
// front (or its own icon, filled). 8 / 10 % state layer. `mono`: the label in the code face (a
// curve's or a style's name).
Item {
    id: root
    property string text
    property string icon
    property bool selected: false
    property bool mono: false
    property bool clickable: true        // false: a label ("On", "In your list"), no Tab stop
    signal clicked()
    onClicked: Sounds.play("tap")

    readonly property color content: selected ? Colors.on_secondary_container : Colors.on_surface_variant
    onSelectedChanged: glyph.pop(0.4)
    readonly property bool lead: icon !== "" || selected
    implicitHeight: 32
    implicitWidth: row.implicitWidth + (lead ? 8 : 16) + 16
    opacity: enabled ? 1 : Look.disabled
    activeFocusOnTab: enabled && clickable

    Rectangle {
        anchors.fill: parent
        radius: Look.cornerSmall
        color: root.selected ? Colors.secondary_container : "transparent"
        border.width: root.selected ? 0 : 1
        border.color: Colors.outline_variant
        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    }
    Rectangle {
        anchors.fill: parent
        radius: Look.cornerSmall
        color: root.content
        opacity: mouse.pressed ? Look.pressed : root.activeFocus ? Look.focus : mouse.containsMouse ? Look.hover : 0
        Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    }
    Row {
        id: row
        x: root.lead ? 8 : 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        SymbolIcon {
            id: glyph
            visible: root.lead
            anchors.verticalCenter: parent.verticalCenter
            text: root.selected ? "check" : root.icon
            size: 18
            color: root.content
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            role: "labelLarge"
            text: root.text
            color: root.content
            font.family: root.mono ? Look.mono : Look.font
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled && root.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
    Keys.onSpacePressed: root.clicked()
    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    FocusRing { corner: Look.cornerSmall }
    Accessible.role: root.clickable ? Accessible.Button : Accessible.StaticText
    Accessible.name: root.text
    Accessible.onPressAction: if (root.clickable) root.clicked()
}
