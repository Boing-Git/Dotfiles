import QtQuick

// M3's search bar, to the token: 56 px, fully round, surface container high, a search icon,
// the text in body large (the placeholder on-surface-variant), a clear button once there's text.
Rectangle {
    id: bar
    property alias text: input.text
    property string placeholder: "Search"
    signal accepted()                   // Enter
    function focusInput() { input.forceActiveFocus() }
    implicitWidth: 360
    implicitHeight: 56
    radius: height / 2
    color: Colors.surface_container_high

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Colors.on_surface
        opacity: hover.containsMouse && !input.activeFocus ? Look.hover : 0
        Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    }
    SymbolIcon {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        text: "search"
        size: 24
        color: Colors.on_surface
    }
    SmoothInput {
        id: input
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: bar.placeholder
        x: 16 + 24 + 16
        width: parent.width - x - (clear.visible ? 48 : 16)
        anchors.verticalCenter: parent.verticalCenter
        color: Colors.on_surface
        font.family: Look.font
        font.pixelSize: Look.type.bodyLarge[0]
        font.letterSpacing: Look.type.bodyLarge[2]
        selectByMouse: true
        selectionColor: Colors.primary
        selectedTextColor: Colors.on_primary
        clip: true
        Keys.onEscapePressed: text = ""
        onAccepted: bar.accepted()
        Txt {
            visible: input.text === ""
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyLarge"
            text: bar.placeholder
            color: Colors.on_surface_variant
        }
    }
    IconButton {
        id: clear
        scale: input.text !== "" ? 1 : 0
        visible: scale > 0.01
        Behavior on scale { NumberAnimation { duration: Look.pop.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.pop.bezier } }
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        icon: "close"
        tip: "Clear"
        onClicked: input.text = ""
    }
    MouseArea { id: hover; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus() }
}
