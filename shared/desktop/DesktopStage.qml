import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../theme"
import "../core/primitives" as Primitives

// Edit mode's stage on one screen (daemons/DesktopEdit.qml): the wallpaper, shrunk, over the windows and under the
// widgets, a toolbar above it (a grid, undo with Ctrl + Z, Done or Escape) and a panel beside it (EditPanel.qml).
PanelWindow {
    id: stage
    required property var modelData
    screen: modelData
    visible: DesktopEdit.raised
    color: "transparent"
    WlrLayershell.namespace: "quickshell-wallpaper"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: DesktopEdit.on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    readonly property string picture: AlbumWall.shown ? AlbumWall.picture : Wallpapers.shown[modelData.name] ? Shared.picture(Wallpapers.shown[modelData.name]) : ""

    function look() { if (wallpaper.status === Image.Ready && around.status === Image.Ready) DesktopEdit.ready() }

    // (round everything: a key that a tool or the panel leaves alone, Escape, still comes here)
    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: DesktopEdit.done()

        // (not from a switch or a button in the panel)
        Keys.onReturnPressed: if (Window.activeFocusItem === keys) DesktopEdit.done()
        Keys.onPressed: e => {
            if (e.key !== Qt.Key_Z || !(e.modifiers & Qt.ControlModifier)) return
            if (e.modifiers & Qt.ShiftModifier) DesktopEdit.redo(); else DesktopEdit.undo()
            e.accepted = true
        }

        Item {
            anchors.fill: parent
            // (over open windows it comes in, it doesn't jump in)
            opacity: Math.min(1, DesktopEdit.go * 6)
            Rectangle { anchors.fill: parent; color: "black" }
            // round it: the wallpaper again, blurred at a quarter of the size (as AlbumWallpaper.qml's) and darkened
            Item {
                x: -80; y: -80
                width: (parent.width + 160) / 4
                height: (parent.height + 160) / 4
                scale: 4
                transformOrigin: Item.TopLeft
                opacity: 0.5
                layer.enabled: stage.visible
                layer.smooth: true
                layer.effect: Vars.lowSpec ? null : blur
                Image { id: around; anchors.fill: parent; onStatusChanged: stage.look(); source: wallpaper.source; sourceSize: Vars.lowSpec ? Qt.size(24, 24) : Qt.size(480, 270); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Component { id: blur; MultiEffect { blurEnabled: true; blurMax: 48; blur: 1; autoPaddingEnabled: false } }
            ClippingRectangle {
                width: stage.width
                height: stage.height
                x: DesktopEdit.shift * stage.width
                y: DesktopEdit.drop * stage.height
                scale: DesktopEdit.scale
                radius: Vars.corner(36) * DesktopEdit.go
                color: Theme.surface_container
                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: DesktopEdit.wanted || DesktopEdit.raised ? (stage.picture === "" ? "" : "file://" + stage.picture.split("/").map(encodeURIComponent).join("/")) : ""
                    sourceSize: Qt.size(stage.modelData.width * stage.modelData.devicePixelRatio, stage.modelData.height * stage.modelData.devicePixelRatio)
                    fillMode: Image.PreserveAspectCrop   // as awww fills the screen
                    asynchronous: true
                    mipmap: true
                    onStatusChanged: stage.look()
                }
                // the grid that moves snap to
                Image {
                    anchors.fill: parent
                    visible: DesktopEdit.grid > 0
                    fillMode: Image.Tile
                    horizontalAlignment: Image.AlignLeft
                    verticalAlignment: Image.AlignTop
                    source: visible ? `data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='${DesktopEdit.grid}' height='${DesktopEdit.grid}'><circle cx='1.5' cy='1.5' r='1.5' fill='white' fill-opacity='0.55'/></svg>` : ""
                }
            }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Primitives.Squircle {
            id: bar
            // in the room over the wallpaper, and as wide a gap from it as the panel
            readonly property real room: stage.height * (1 - DesktopEdit.scale) / 2 + DesktopEdit.drop * stage.height
            x: Math.max(12, (stage.width - width) / 2 + DesktopEdit.shift * stage.width)
            y: (room - height) / 2 - (1 - DesktopEdit.go) * 130
            width: tools.width + 16
            height: 64
            radius: height / 2
            color: Theme.panel
            Row {
                id: tools
                anchors.centerIn: parent
                spacing: 4
                opacity: DesktopEdit.on && DesktopEdit.go > 0.98 ? 1 : 0
                Primitives.PanelFade on opacity { after: 0 }
                Repeater {
                    model: [{ label: "Widgets", icon: "widgets", tab: "widgets" }, { label: "Style", icon: "palette", tab: "style" }]
                    Tool {
                        required property var modelData
                        label: modelData.label
                        icon: modelData.icon
                        on: DesktopEdit.tab === modelData.tab
                        onUsed: DesktopEdit.tab = on ? "" : modelData.tab
                    }
                }
                Item { width: 8; height: 1 }
                Tool { says: "Snap to a grid"; icon: "grid_on"; on: DesktopEdit.grid > 0; onUsed: DesktopEdit.grid = on ? 0 : 24 }
                Item { width: 8; height: 1 }
                Tool { says: "Undo"; icon: "undo"; toggle: false; enabled: DesktopEdit.past.length > 0; onUsed: DesktopEdit.undo() }
                Tool { says: "Redo"; icon: "redo"; toggle: false; enabled: DesktopEdit.future.length > 0; onUsed: DesktopEdit.redo() }
                Item { width: 8; height: 1 }
                Tool { label: "Done"; icon: "check"; main: true; toggle: false; onUsed: DesktopEdit.done() }
            }
        }

        // beside it: the widgets or the style
        EditPanel {
            id: panel
            x: stage.width - stage.width * 0.235 * DesktopEdit.side * Math.min(1, DesktopEdit.go)
            y: (1 - 0.705) / 2 * stage.height + 0.0327 * stage.height
            width: stage.width * 0.198
            height: stage.height * 0.705
            visible: x < stage.width
            page: DesktopEdit.shownTab
            open: DesktopEdit.tab !== "" && DesktopEdit.side > 0.98 && DesktopEdit.go > 0.98
        }
    }

    component Tool: Primitives.Squircle {
        id: tool
        property string label
        property string icon
        property bool on: false
        property bool main: false        // the one button of its kind
        property bool toggle: true       // it stays on
        property string says: label
        signal used()
        readonly property color ink: main ? Theme.on_primary : on ? Theme.on_secondary_container : Theme.on_surface_variant
        width: label === "" ? 48 : inside.width + 32
        opacity: enabled ? 1 : 0.38
        height: 48
        radius: on || main ? height / 2 : Vars.corner(12)
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        color: main ? Theme.primary : on ? Theme.secondary_container : Theme.part(Theme.surface_container_high)
        activeFocusOnTab: true
        Keys.onSpacePressed: used()
        Keys.onReturnPressed: used()
        Keys.onEnterPressed: used()
        Accessible.role: Accessible.Button
        Accessible.name: says
        Accessible.checkable: toggle
        Accessible.checked: on
        Primitives.Squircle { anchors.fill: parent; radius: tool.radius; color: Qt.alpha(tool.ink, mouse.pressed ? 0.1 : mouse.containsMouse ? 0.08 : 0); Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        border.width: tool.activeFocus ? 2 : 0; border.color: Theme.primary }
        Row {
            id: inside
            anchors.centerIn: parent
            spacing: 8
            SymbolIcon { id: glyph; anchors.verticalCenter: parent.verticalCenter; text: tool.icon; size: 20; filled: tool.on; color: tool.ink }
            Primitives.QsText { visible: tool.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: tool.label; font.family: Vars.fontFamily; font.pixelSize: 14; setWeight: 600; color: tool.ink }
        }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); glyph.pop(); tool.used() } }
    }
}
