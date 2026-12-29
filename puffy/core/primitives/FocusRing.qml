import QtQuick
import "../../theme"

// The keyboard focus: an outline round its target (its parent unless set) while the parent holds
// the keys (Tab, the arrows, or a panel opening on it). M3's focus indicator: 3 px, 2 px out, the
// secondary colour; its corners follow the target's (a Rectangle's radius or corner radii, else 12)
Squircle {
    property Item target: parent
    // while the parent holds the keys; a list's row sets it to "the list holds the keys and this
    // is its current row" instead (the list moves the row, not the focus)
    property bool shown: parent && parent.activeFocus

    readonly property real offset: 2
    readonly property real base: target && target.radius !== undefined ? target.radius : 12
    x: target ? target.mapToItem(parent, 0, 0).x - offset : 0
    y: target ? target.mapToItem(parent, 0, 0).y - offset : 0
    width: (target ? target.width : 0) + offset * 2
    height: (target ? target.height : 0) + offset * 2
    topLeftRadius: (target && target.topLeftRadius !== undefined ? target.topLeftRadius : base) + offset
    topRightRadius: (target && target.topRightRadius !== undefined ? target.topRightRadius : base) + offset
    bottomLeftRadius: (target && target.bottomLeftRadius !== undefined ? target.bottomLeftRadius : base) + offset
    bottomRightRadius: (target && target.bottomRightRadius !== undefined ? target.bottomRightRadius : base) + offset
    color: "transparent"
    border.width: 3
    border.color: Theme.secondary
    antialiasing: true
    z: 1000
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

    // (in black and white a picked part is as white as the ring: a dark line keeps them apart)
    Squircle {
        visible: Theme.mono
        anchors.fill: parent
        anchors.margins: 3
        topLeftRadius: Math.max(0, parent.topLeftRadius - 3)
        topRightRadius: Math.max(0, parent.topRightRadius - 3)
        bottomLeftRadius: Math.max(0, parent.bottomLeftRadius - 3)
        bottomRightRadius: Math.max(0, parent.bottomRightRadius - 3)
        color: "transparent"
        border.width: 1
        border.color: Theme.on_secondary
    }
}
