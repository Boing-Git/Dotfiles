import QtQuick
import "../.."
import "../../theme"

// The picture of a launcher row (LauncherModel.row): a copied picture, an emoji, a symbol, or an
// app's icon
Item {
    id: root
    property var row: null
    property real size: 40
    property color ink: Theme.on_surface
    width: size
    height: size

    Loader {
        anchors.fill: parent
        // (a row taken out of the list has nothing left to say while its card goes)
        sourceComponent: !root.row || !root.row.key ? null : root.row.glyph ? glyph : root.row.iconName ? symbol : picture
    }
    Component {
        id: picture
        Image {
            readonly property bool copied: root.row.picture !== ""
            source: copied ? "file://" + root.row.picture : "image://icon/" + root.row.icon
            fillMode: Image.PreserveAspectFit
            sourceSize.width: copied ? 256 : 96
            sourceSize.height: copied ? 256 : 96
            asynchronous: true
            cache: true
            mipmap: true
        }
    }
    Component {
        id: symbol
        SymbolIcon {
            size: root.size
            text: root.row.iconName
            color: root.row.danger ? Theme.error : root.ink
        }
    }
    Component {
        id: glyph
        // (plain Text: a colour emoji is a picture in its font, not an outline)
        Text {
            text: root.row.glyph
            font.pixelSize: root.size * 0.82
            color: root.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
