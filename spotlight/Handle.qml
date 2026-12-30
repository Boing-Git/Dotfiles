import QtQuick
import Quickshell
import Quickshell.Wayland

// The way in with the mouse: a small handle in the middle of the bar's edge. The mouse near it swells it
// into M3E's round-cornered button; a click opens the bar, which comes up from right there. Fullscreen windows
// cover it. (Settings app → Spotlight → Handle takes it away: the keys still work.)
PanelWindow {
    id: win
    property bool shown: true
    signal opened()

    // the edge it's on. A new one (Settings app → Spotlight → Edge): it goes out over the old one and comes in over that
    // (taken over, not bound: bound, it would be there before it had gone out)
    property string edge: "top"
    Component.onCompleted: edge = Settings.edge
    readonly property bool upright: edge === "left" || edge === "right"
    property bool moving: false
    Connections { target: Settings; function onEdgeChanged() { win.moving = true; move.restart() } }
    Timer { id: move; interval: Ease.calm ? 1 : 320; onTriggered: { win.edge = Settings.edge; arrive.restart() } }
    Timer { id: arrive; interval: 60; onTriggered: win.moving = false }
    readonly property bool out: shown && !moving

    anchors { top: edge !== "bottom"; bottom: edge !== "top"; left: edge !== "right"; right: edge !== "left" }
    implicitHeight: 120
    implicitWidth: 120
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "spotlight-handle"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // only the edge under the handle takes the mouse; once it has swollen, the button and the way to it do too
    mask: Region { item: hit }

    readonly property bool near: out && (area.containsMouse || calm.running)
    // (it doesn't snap shut the moment the mouse slips off)
    Timer { id: calm; interval: 260 }
    Connections { target: area; function onContainsMouseChanged() { if (!area.containsMouse) calm.restart(); else if (win.shown) Sounds.tick() } }

    Item {
        id: hit
        readonly property real along: !win.out ? 0 : win.near ? 120 : 200
        readonly property real deep: !win.out ? 0 : win.near ? 96 : 8
        width: win.upright ? deep : along
        height: win.upright ? along : deep
        x: win.edge === "left" ? 0 : win.edge === "right" ? win.width - width : (win.width - width) / 2
        y: win.edge === "top" ? 0 : win.edge === "bottom" ? win.height - height : (win.height - height) / 2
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
        // how far in from the edge it is (out of sight: past it), which is all that moves it
        property real inset: win.out ? win.near ? 20 : 6 : -13
        Behavior on inset { Move { ease: Ease.resize } }
        x: win.edge === "left" ? inset : win.edge === "right" ? win.width - width - inset : (win.width - width) / 2
        y: win.edge === "top" ? inset : win.edge === "bottom" ? win.height - height - inset : (win.height - height) / 2
        width: win.near ? 64 : win.upright ? 5 : 88
        height: win.near ? 64 : win.upright ? 88 : 5
        radius: win.near ? area.pressed ? 16 : 22 : 2.5
        scale: area.pressed ? 0.92 : 1
        antialiasing: true
        color: win.near ? Colors.primary_container : Colors.on_surface
        border.width: win.near ? 0 : 1
        border.color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.4)
        opacity: win.near ? 1 : 0.7
        Behavior on width { enabled: !win.moving; Move { ease: Ease.resize } }
        Behavior on height { enabled: !win.moving; Move { ease: Ease.resize } }
        Behavior on radius { Move { ease: Ease.corners } }
        Behavior on scale { Move { ease: Ease.corners } }
        Behavior on color { ColorAnimation { duration: Ease.fade } }
        Behavior on opacity { NumberAnimation { duration: Ease.fade } }
        SymbolIcon { anchors.centerIn: parent; text: "search"; size: 30; weight: 500; color: Colors.on_primary_container; opacity: win.near ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Ease.fade } } }
    }
}
