import QtQuick
import "../.."

// In edit mode a widgets' window shrinks with the wallpaper (daemons/DesktopEdit.qml): one in each.
Item {
    id: root
    required property var panel
    // over open windows the widgets come and go with the wallpaper under them, or they'd flash up on the windows as
    // their window comes to the front and goes back behind (a moment later than they are told)
    readonly property bool covered: DesktopEdit.covered(panel.screen)
    property bool leaving: false
    Connections { target: DesktopEdit; function onRaisedChanged() { root.leaving = !DesktopEdit.raised && root.covered; if (root.leaving) left.restart() } }
    Timer { id: left; interval: 150; onTriggered: root.leaving = false }
    Binding { target: root.panel.contentItem; property: "opacity"; value: root.leaving ? 0 : DesktopEdit.raised && root.covered ? Math.min(1, DesktopEdit.go * 6) : 1 }
    Binding { target: root.panel.contentItem; property: "scale"; value: DesktopEdit.scale }
    Binding { target: root.panel.contentItem; property: "x"; value: DesktopEdit.shift * root.panel.width }
    Binding { target: root.panel.contentItem; property: "y"; value: DesktopEdit.drop * root.panel.height }
    // (where the mouse is taken goes by the items: its x means nothing there, but changing it has it worked out anew)
    property int stir: 0              // a widget was resized
    Connections { target: DesktopEdit; function onSpotsChanged() { root.stir = (root.stir + 1) % 1000 } }
    Binding { target: root.panel.mask; property: "x"; value: DesktopEdit.scale * 100000 + stir }
}
