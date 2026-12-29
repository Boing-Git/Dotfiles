import QtQuick
import QtQuick.Layouts
import Quickshell

// One M3 list item, as SettingsList draws its settings: 56 px (72 for two lines, 88 for three), a leading
// icon, picture or monogram, the headline and its supporting text, and whatever is put in it at the
// end (a Toggle, a Button, IconButtons). `clickable` gives it the state layer and `clicked`.
Item {
    id: row
    property string icon: ""
    property bool iconFilled: false
    // an app or a package: its own icon (its name, or its file), or its first letter where it has
    // none, in M3's 40 px avatar
    property string appIcon: ""
    // a picture in place of the icon; 56 px: a thumbnail, M3's image list item (the row is 72 high)
    property string image: appIcon === "" ? "" : appIcon.startsWith("/") ? "file://" + appIcon : Quickshell.iconPath(appIcon, true)
    property int imageSize: appIcon !== "" ? 40 : 24
    property string label
    property string help: ""
    property color helpColor: Colors.on_surface_variant
    property bool clickable: false
    // picked (a connected network, a running process): the secondary container behind it
    property bool picked: false
    default property alias trailing: end.data
    // what belongs to it, under its words in the same container (a password field, what changed)
    property alias under: foot.data
    // what's drawn on its container, under its words (AiGlow's colours)
    property alias behind: back.data
    signal clicked()
    onClicked: Sounds.play("tap")
    readonly property bool listRow: true   // (Segment.qml)
    property Item segmentOf: row           // (its Segment's `row`)

    Layout.fillWidth: true
    activeFocusOnTab: clickable
    Keys.onReturnPressed: if (clickable) clicked()
    Keys.onEnterPressed: if (clickable) clicked()
    Keys.onSpacePressed: if (clickable) clicked()
    Accessible.role: clickable ? Accessible.Button : Accessible.ListItem
    Accessible.name: label
    Accessible.description: help
    Accessible.onPressAction: if (clickable) clicked()
    readonly property real head: Math.max(words.implicitHeight > 24 ? 72 : 56, words.implicitHeight + 24, image !== "" ? imageSize + 16 : 0)
    implicitHeight: head + (foot.implicitHeight > 0 ? foot.implicitHeight + 12 : 0)

    Segment { mouse: hit; picked: row.picked; row: row.segmentOf }
    Item { id: back; anchors.fill: parent }
    MouseArea {
        id: hit
        width: parent.width
        height: row.head
        enabled: row.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
    }
    SymbolIcon {
        id: lead
        visible: row.icon !== "" && row.image === ""
        x: 16
        y: (row.head - height) / 2
        text: row.icon
        size: 24
        filled: row.iconFilled
        color: row.picked ? Colors.on_secondary_container : Colors.on_surface_variant
    }
    Image {
        visible: row.image !== ""
        x: 16
        y: (row.head - height) / 2
        width: row.imageSize
        height: row.imageSize
        sourceSize: Qt.size(row.imageSize * 2, row.imageSize * 2)
        fillMode: Image.PreserveAspectFit
        source: row.image
    }
    Rectangle {
        id: avatar
        visible: row.appIcon !== "" && row.image === ""
        x: 16
        y: (row.head - height) / 2
        width: 40
        height: 40
        radius: 20
        color: Colors.primary_container
        Txt { anchors.centerIn: parent; role: "titleMedium"; text: row.label.charAt(0).toUpperCase(); color: Colors.on_primary_container }
    }
    Column {
        id: words
        x: row.image !== "" ? row.imageSize + 32 : avatar.visible ? 72 : lead.visible ? 56 : 16
        y: (row.head - height) / 2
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
        y: (row.head - height) / 2
        spacing: 8
    }
    ColumnLayout {
        id: foot
        x: words.x
        y: row.head
        width: parent.width - x - 16
        spacing: 8
    }
}
