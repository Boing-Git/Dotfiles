import QtQuick
import QtQuick.Shapes
import "m3shapes.js" as M3

// One drawing of pictures.js, 64 × 40: a tile's (Pictures.qml), or a menu's own choice
Rectangle {
    id: screen
    property var pic: ({})
    property bool on: false
    // what moves in it comes in from where it comes from
    function play() { if (!Shared.reduceMotion && (pic.parts || []).some(p => p.dx || p.dy)) go.restart() }

    width: 64
    height: 40
    radius: 6
    color: pic.screen ? Colors.surface : "transparent"
    clip: !!pic.screen
    // 0: where it comes from, 1: in its place
    property real there: 1
    NumberAnimation { id: go; target: screen; property: "there"; from: 0; to: 1; duration: Look.slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.slide.bezier }

    Repeater {
        // (by number: a part that only moved goes there instead of being made again)
        model: screen.pic.parts ? screen.pic.parts.length : 0
        Rectangle {
            required property int index
            readonly property var it: (screen.pic.parts || [])[index] || ({ x: 0, y: 0, w: 0, h: 0, r: 0, c: "primary", o: 0, dx: 0, dy: 0 })
            x: it.x + (1 - screen.there) * it.dx
            y: it.y + (1 - screen.there) * it.dy
            width: it.w
            height: it.h
            radius: it.r
            color: Colors[it.c] || Colors.primary
            opacity: it.o
            border.width: it.line ? 1 : 0
            border.color: Colors.outline
            antialiasing: true
        }
    }
    Loader {
        anchors.centerIn: parent
        active: !!screen.pic.shape
        sourceComponent: Component {
            Shape {
                width: 40; height: 40
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: screen.on ? Colors.primary : Colors.on_surface_variant
                    scale: Qt.size(0.4, 0.4)
                    PathSvg { path: M3.paths[screen.pic.shape] || M3.paths["Circle"] }
                }
            }
        }
    }
    SymbolIcon { visible: !!screen.pic.icon; anchors.centerIn: parent; text: screen.pic.icon || ""; size: 28; filled: screen.on; color: screen.on ? Colors.primary : Colors.on_surface_variant }
}
