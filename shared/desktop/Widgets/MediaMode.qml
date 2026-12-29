import QtQuick
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives

// Shuffle or repeat: in primary, with a dot under it, while it's on.
SymbolIcon {
    id: mode
    property bool on: false
    signal used()
    size: 22
    color: on ? Theme.primary : Theme.on_surface_variant
    Accessible.role: Accessible.Button
    Rectangle {
        visible: mode.on
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom }
        width: 4
        height: 4
        radius: 2
        color: Theme.primary
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
        activeFocusOnTab: true
        Primitives.FocusRing { target: mode }
        onClicked: activate()
        function activate() { mode.pop(); mode.used() }
    }
}
