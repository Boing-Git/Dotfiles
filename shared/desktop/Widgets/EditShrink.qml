import QtQuick
import "../.."

// In edit mode a widgets' window shrinks with the wallpaper (daemons/DesktopEdit.qml): one in each.
Item {
    id: root
    required property var panel
    Binding { target: root.panel.contentItem; property: "scale"; value: DesktopEdit.scale }
    Binding { target: root.panel.contentItem; property: "x"; value: DesktopEdit.shift * root.panel.width }
    Binding { target: root.panel.contentItem; property: "y"; value: DesktopEdit.drop * root.panel.height }
    // (where the mouse is taken goes by the items: its x means nothing there, but changing it has it worked out anew)
    property int stir: 0              // a widget was resized
    Connections { target: DesktopEdit; function onSpotsChanged() { root.stir = (root.stir + 1) % 1000 } }
    Binding { target: root.panel.mask; property: "x"; value: DesktopEdit.scale * 100000 + stir }
}
