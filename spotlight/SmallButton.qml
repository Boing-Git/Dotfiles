import QtQuick

// A round button with a symbol, for a row's end and the player: squarer while pressed.
Rectangle {
    id: button
    property string icon: ""
    property string label: ""
    property real size: 40
    property bool filled: false
    property color ink: filled ? Colors.on_primary : Colors.on_surface_variant
    property alias hovered: area.containsMouse
    signal clicked()
    width: size; height: size
    radius: area.pressed ? size * 0.28 : size / 2
    color: filled ? Colors.primary : "transparent"
    opacity: enabled ? 1 : 0.38
    Behavior on radius { Move { ease: Ease.corners } }
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()
    Rectangle { anchors.fill: parent; radius: parent.radius; color: button.ink; opacity: area.pressed ? 0.12 : area.containsMouse ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: Ease.fade } } }
    SymbolIcon { anchors.centerIn: parent; text: button.icon; size: button.size * 0.55; filled: true; color: button.ink }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
}
