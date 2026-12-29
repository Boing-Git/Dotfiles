import QtQuick

// One item in the middle piece: its symbol (or the app's own icon) on a cookie, its name under it; a wallpaper is
// its picture.
Item {
    id: cell
    property var item: null
    property var face: ({ name: "", icon: "", image: "" })
    property bool turning: false
    // how far the piece has grown to a picture's height, 0.4 .. 1
    property real tall: 1
    readonly property bool wall: !!item && !!item.file
    anchors.fill: parent

    Loader {
        anchors.fill: parent
        active: cell.wall
        sourceComponent: Item {
            Rectangle { anchors.fill: parent; color: Colors.surface_container_highest }
            Image {
                id: picture
                anchors.fill: parent
                source: cell.face.image
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: 360
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Ease.fade } }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.35; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.62) }
                }
            }
            SmoothText {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; bottomMargin: 8 + 10 * cell.tall }
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: cell.face.name
                font.pixelSize: 12 + 4 * cell.tall
                font.weight: 800
                color: "white"
            }
        }
    }

    Column {
        visible: !cell.wall
        anchors.centerIn: parent
        spacing: 6
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 52; height: 52
            Cookie { anchors.fill: parent; kind: cell.item && !cell.wall ? cell.item.type : "App"; color: Colors.primary; turning: cell.turning && !cell.wall }
            Image { id: icon; anchors.centerIn: parent; width: 32; height: 32; source: cell.wall ? "" : cell.face.image || ""; sourceSize: Qt.size(64, 64); asynchronous: true; visible: status === Image.Ready }
            SymbolIcon { anchors.centerIn: parent; visible: !icon.visible; text: cell.face.icon || ""; size: 27; filled: true; color: Colors.on_primary }
        }
        SmoothText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, cell.width - 12)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: cell.face.short || cell.face.name
            font.pixelSize: 12
            font.weight: 800
            color: Colors.ink(Colors.on_primary_container, Colors.primary_container)
        }
    }
}
