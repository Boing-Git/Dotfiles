import QtQuick

// The glass under a card or a pill (`of`, a rounded box lying straight in its window) while the
// design is Liquid Glass: the same box, drawn into the window's glass (Glass.qml). The card itself
// keeps its words and goes transparent.
Rectangle {
    required property Item of
    required property Item glass
    property string kind: "neutral"

    parent: glass.shapes
    visible: glass.on && of.visible
    x: of.x
    y: of.y
    width: of.width
    height: of.height
    radius: of.radius
    scale: of.scale
    transformOrigin: of.transformOrigin
    opacity: of.opacity
    antialiasing: true
    color: glass.paint(kind)
    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
}
