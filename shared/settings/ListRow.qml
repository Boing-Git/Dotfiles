import QtQuick
import QtQuick.Layouts

// One M3 list item, as SettingsList draws its settings: 56 px (72 with a second line), a leading
// icon, the headline and its supporting text, and whatever is put in it at the end (a Toggle, a
// Button, IconButtons). `clickable` gives it the state layer and `clicked`.
Item {
    id: row
    property string icon: ""
    property bool iconFilled: false
    property string image: ""           // a picture in place of the icon (an app's own icon)
    property string label
    property string help: ""
    property color helpColor: Colors.on_surface_variant
    property bool clickable: false
    // picked (a connected network, a running process): the secondary container behind it
    property bool picked: false
    default property alias trailing: end.data
    signal clicked()
    readonly property bool listRow: true   // the line above the next row (Divider.qml)

    Layout.fillWidth: true
    implicitHeight: Math.max(words.implicitHeight > 24 ? 72 : 56, words.implicitHeight + 16)

    Rectangle {
        anchors.fill: parent
        radius: Look.cornerLarge
        color: row.picked ? Colors.secondary_container : Colors.on_surface
        opacity: row.picked ? 1 : !row.clickable ? 0 : mouse.pressed ? Look.pressed : mouse.containsMouse ? Look.hover : 0
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: row.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
    Icon {
        id: lead
        visible: row.icon !== "" && row.image === ""
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        name: row.icon
        size: 24
        filled: row.iconFilled
        color: row.picked ? Colors.on_secondary_container : Colors.on_surface_variant
    }
    Image {
        visible: row.image !== ""
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        sourceSize: Qt.size(48, 48)
        source: row.image
    }
    Column {
        id: words
        x: lead.visible || row.image !== "" ? 56 : 16
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - end.width - (end.width ? 32 : 16)
        Txt { width: parent.width; role: "bodyLarge"; text: row.label; elide: Text.ElideRight; color: row.picked ? Colors.on_secondary_container : Colors.on_surface }
        Txt {
            visible: text !== ""
            width: parent.width
            role: "bodyMedium"
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: row.help
            color: row.picked ? Colors.on_secondary_container : row.helpColor
        }
    }
    Row {
        id: end
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
    Divider {}
}
