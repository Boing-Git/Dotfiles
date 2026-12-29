import QtQuick
import "../../theme"

// Circular icon button (back buttons, close buttons, etc). Used throughout the Control Center
// submenus (WifiMenu, BluetoothMenu, SoundMenu) and anywhere else that needs the
// same hover/press-tinted circle.
Squircle {
    id: root

    property string icon: ""
    property int size: 40
    property int iconSize: 20
    property color iconColor: selected ? Theme.on_secondary_container : Theme.on_surface
    property bool selected: false        // a toggle that is on: tonal fill, medium corner (M3E)

    signal clicked()
    property alias glyph: glyph

    // the keys (core/keynav.js): Tab and the arrows reach it, Enter / Space work it
    activeFocusOnTab: true
    function activate() { Sounds.play("tap"); glyph.pop(); root.clicked() }
    FocusRing {}

    width: size
    height: size
    radius: mouseArea.pressed ? 8 : selected ? 12 : size / 2   // M3E press morph; selected goes square
    Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
    antialiasing: true
    color: selected && !mouseArea.pressed && !mouseArea.containsMouse ? Theme.secondary_container
         : mouseArea.pressed ? Qt.rgba(Theme.on_surface.r, Theme.on_surface.g, Theme.on_surface.b, 0.10) : (mouseArea.containsMouse ? Qt.rgba(Theme.on_surface.r, Theme.on_surface.g, Theme.on_surface.b, 0.08) : "transparent")
    Behavior on color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

    SymbolIcon {
        id: glyph
        anchors.centerIn: parent
        size: root.iconSize
        color: root.iconColor
        text: root.icon
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }
}
