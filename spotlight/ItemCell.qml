import QtQuick

// One item in the middle piece: its symbol (or the app's own icon) on a cookie, its name under it; a wallpaper is
// its picture, whole and in its own shape, with its name on a strip below. The piece takes its size from it (Bar.qml),
// and while it's still growing or shrinking the picture is as big as fits.
Item {
    id: cell
    property var item: null
    property var face: ({ name: "", icon: "", image: "" })
    property bool turning: false
    // how big a wallpaper is read: big enough for the biggest it's shown
    property size read: Qt.size(1024, 1024)
    readonly property bool wall: !!item && !!item.file
    anchors.fill: parent

    Loader {
        anchors.fill: parent
        active: cell.wall
        sourceComponent: Item {
            id: sheet
            readonly property real room: Math.max(1, height - strip.height)
            readonly property real ratio: Items.ratios[cell.item.file] || width / room
            readonly property real wide: Math.min(width, room * ratio)
            // (a hair short of an edge is the edge: sizes are whole px)
            readonly property bool fits: Math.abs(width - wide) < 3 && Math.abs(room - wide / ratio) < 3
            // (while the piece is still another shape: its own colours, faint, where the picture doesn't reach yet)
            Image { visible: !sheet.fits && picture.status === Image.Ready; width: parent.width; height: sheet.room; source: picture.source; sourceSize: cell.read; mipmap: true; asynchronous: true; opacity: 0.5 }
            Image {
                id: picture
                width: sheet.fits ? sheet.width : sheet.wide
                height: sheet.fits ? sheet.room : sheet.wide / sheet.ratio
                x: (sheet.width - width) / 2
                y: (sheet.room - height) / 2
                source: cell.face.image
                asynchronous: true
                sourceSize: cell.read
                mipmap: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Ease.fade } }
                onStatusChanged: if (status === Image.Ready && cell.item) Items.learn(cell.item.file, implicitWidth / implicitHeight)
            }
            SymbolIcon { anchors.centerIn: picture; visible: picture.status !== Image.Ready; text: picture.status === Image.Error ? "broken_image" : "image"; size: 40; filled: true; color: Colors.on_primary_container; opacity: 0.4 }
            Caption { id: strip; anchors.bottom: parent.bottom; width: parent.width; height: implicitHeight; text: cell.face.name }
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
            width: Math.max(1, cell.width - 16)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: cell.face.name
            font.pixelSize: 12
            font.weight: 800
            color: Colors.ink(Colors.on_primary_container, Colors.primary_container)
        }
    }
}
