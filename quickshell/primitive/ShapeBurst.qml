import QtQuick
import QtQuick.Shapes
import "../variables.js" as Vars

// What an M3 shape does as something lands in it (or it is flipped): its outline runs out of it as
// a ring, as Droplet's circles do when joined, and eight dots fly off from round its edge. One is
// enough for a whole layer:
//   ShapeBurst { id: burst; color: Roles.primary }
//   burst.at(x, y, 44, "Sunny")       // the shape's middle (this item's px), its size and name
//   burst.land(x, y, 44, "Sunny")     // the same, as what was let go gets there
Item {
    id: root

    // primitives never pick a colour: always pass one in
    required property color color

    // how far the ring runs out (times the shape's size), how thick it starts and the dots' size
    // (px), and how long it all takes
    property real reach: 2
    property real line: 4
    property real dot: 9
    property int time: 560

    // ms until what was let go has flown in and shrunk away (DragGhost's springs)
    property int flight: 110
    function land(x, y, size, shape) { at(x, y, size, shape, flight) }
    function at(x, y, size, shape, after) {
        ring.x = x - size / 2
        ring.y = y - size / 2
        ring.size = size
        ring.name = shape
        wait.duration = after || 0
        run.restart()
    }

    // 0 it lands .. 1 gone: out fast and slowing down, fading only towards the end
    property real t: 1
    readonly property real out: 1 - Math.pow(1 - t, 3)
    readonly property real fade: 1 - t * t
    SequentialAnimation {
        id: run
        PropertyAction { target: root; property: "t"; value: 1 }
        PauseAnimation { id: wait }
        NumberAnimation { target: root; property: "t"; from: 0; to: 1; duration: root.time }
    }

    M3Shapes { id: shapes }

    Shape {
        id: ring
        property string name: "Circle"
        property real size: 0
        width: size
        height: size
        visible: root.t < 1
        opacity: 0.7 * root.fade
        scale: 1 + (root.reach - 1) * root.out
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.line * root.fade / ring.scale
            fillColor: "transparent"
            scale: shapes.fitScale(ring)
            PathSvg { path: shapes.getPath(ring.name) }
        }
    }

    // the dots, every other one further out; they are a flourish: none with nothing bouncing
    Repeater {
        model: root.t < 1 && !Prefs.calm ? shapes.getOutlinePoints(ring.name, 8) : []
        Rectangle {
            required property var modelData
            required property int index
            readonly property real far: ring.width / shapes.box * (1 + (index % 2 ? 1.2 : 1.7) * root.out)
            width: root.dot * root.fade
            height: width
            radius: width / 2
            color: root.color
            x: ring.x + ring.width / 2 + (modelData.x - shapes.box / 2) * far - width / 2
            y: ring.y + ring.height / 2 + (modelData.y - shapes.box / 2) * far - height / 2
        }
    }
}
