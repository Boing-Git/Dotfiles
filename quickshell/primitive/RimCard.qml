import QtQuick

// Something upright just outside a dial's rim, on its middle line, that shows once the dial is all the way open (what a
// dial has no room for: a notification's buttons, a search's answer). Put it beside the dial in its window, not in it.
//
//   RimCard { dial: dialItem; shown: …; width: …; height: …  … }
Item {
    id: root
    required property var dial
    property bool shown: true
    property real gap: 14

    readonly property real dirX: Math.cos(dial.midDeg * Math.PI / 180)
    readonly property real dirY: Math.sin(dial.midDeg * Math.PI / 180)
    readonly property bool there: shown && dial.open && dial.currentSize > dial.expandedSize * 0.98

    // its nearest corner (or the middle of its nearest side) is the point `gap` past the rim
    x: dial.x + dial.centerX + (dial.expandedSize + gap) * dirX - width * (dirX > 0.3 ? 0 : dirX < -0.3 ? 1 : 0.5)
    y: dial.y + dial.centerY + (dial.expandedSize + gap) * dirY - height * (dirY > 0.3 ? 0 : dirY < -0.3 ? 1 : 0.5)
    opacity: there ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
}
