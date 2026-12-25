import QtQuick

// The glass under a card or a pill (`of`, a rounded box) while the design is Liquid Glass: the same box,
// drawn into the window's glass (GlassBody.qml). The card itself keeps its words and goes transparent.
// `nested`: it doesn't lie straight in its window, so where it is gets looked up each frame.
Rectangle {
    id: root
    required property Item of
    required property Item glass
    property string kind: "neutral"
    property bool nested: false
    property point at: Qt.point(0, 0)
    FrameAnimation {
        running: root.nested && root.visible
        onTriggered: {
            const p = root.of.mapToItem(root.glass, root.of.width / 2, root.of.height / 2)
            if (p.x - root.width / 2 !== root.at.x || p.y - root.height / 2 !== root.at.y) root.at = Qt.point(p.x - root.width / 2, p.y - root.height / 2)
        }
    }

    parent: glass.shapes
    visible: glass.on && of.visible
    x: nested ? at.x : of.x
    y: nested ? at.y : of.y
    width: of.width
    height: of.height
    radius: of.radius
    scale: of.scale
    transformOrigin: of.transformOrigin
    opacity: of.opacity
    antialiasing: true
    color: glass.paint(kind)
    Behavior on color { ColorAnimation { duration: 180 } }
}
