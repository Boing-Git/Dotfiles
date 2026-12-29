import QtQuick
import "../.."
import "../../theme"

// The picture of a launcher row (LauncherModel.row): a symbol, or an app's icon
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
        sourceComponent: !root.row || !root.row.key ? null : root.row.iconName ? symbol : picture
    }
    Component {
        id: picture
        Image {
            source: "image://icon/" + root.row.icon
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(96, 96)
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
            color: root.ink
        }
    }
}
