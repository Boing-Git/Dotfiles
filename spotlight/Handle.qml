import QtQuick
import Quickshell
import Quickshell.Wayland

// The way in with the mouse: a small handle in the middle of the bottom edge. The mouse near it swells it
// into M3E's round-cornered button; a click opens the bar, which comes up from right there. Fullscreen windows
// cover it. (Settings app → Spotlight → Handle takes it away: the keys still work.)
PanelWindow {
    id: win
    property bool shown: true
    signal opened()

    anchors { bottom: true; left: true; right: true }
    implicitHeight: 120
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "spotlight-handle"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // only the edge under the handle takes the mouse; once it has swollen, the button and the way to it do too
    mask: Region { item: hit }

    readonly property bool near: shown && (area.containsMouse || calm.running)
    // (it doesn't snap shut the moment the mouse slips off)
    Timer { id: calm; interval: 260 }
    Connections { target: area; function onContainsMouseChanged() { if (!area.containsMouse) calm.restart(); else if (win.shown) Sounds.tick() } }

    Item {
        id: hit
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: !win.shown ? 0 : win.near ? 120 : 200
        height: !win.shown ? 0 : win.near ? 96 : 8
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            // (on the click, not the press: the bar takes the keys, and Hyprland would drop the button)
            onClicked: { calm.stop(); win.opened() }
        }
    }

    Rectangle {
        id: button
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.height - (win.shown ? win.near ? height + 20 : height + 6 : -8)
        width: win.near ? 64 : 88
        height: win.near ? 64 : 5
        radius: win.near ? area.pressed ? 16 : 22 : 2.5
        scale: area.pressed ? 0.92 : 1
        antialiasing: true
        color: win.near ? Colors.primary_container : Colors.on_surface
        border.width: win.near ? 0 : 1
        border.color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.4)
        opacity: win.near ? 1 : 0.7
        Behavior on y { Move { ease: Ease.resize } }
        Behavior on width { Move { ease: Ease.resize } }
        Behavior on height { Move { ease: Ease.resize } }
        Behavior on radius { Move { ease: Ease.corners } }
        Behavior on scale { Move { ease: Ease.corners } }
        Behavior on color { ColorAnimation { duration: Ease.fade } }
        Behavior on opacity { NumberAnimation { duration: Ease.fade } }
        SymbolIcon { anchors.centerIn: parent; text: "search"; size: 30; weight: 500; color: Colors.on_primary_container; opacity: win.near ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Ease.fade } } }
    }
}
