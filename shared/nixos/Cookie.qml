import QtQuick
import QtQuick.Shapes
import "settings"
import "settings/m3shapes.js" as M3

// An icon on one of M3E's shapes (m3shapes.js): the status card's snowflake, each Discover card's.
Item {
    id: root
    property string shape: "12SidedCookie"
    property string icon
    property color color: Colors.primary
    property color ink: Colors.on_primary
    property real size: 48
    property bool spinning: false
    implicitWidth: size
    implicitHeight: size

    Item {
        anchors.fill: parent
        // a cookie turns slowly while a job runs (it's round enough to read as "working")
        RotationAnimator on rotation { running: root.spinning; loops: Animation.Infinite; from: 0; to: 360; duration: 6000 }
        Shape {
            width: 100
            height: 100
            scale: root.size / 100
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: root.color
                strokeColor: "transparent"
                PathSvg { path: M3.paths[root.shape] || M3.paths.Circle }
            }
        }
    }
    SymbolIcon { anchors.centerIn: parent; text: root.icon; size: root.size * 0.5; color: root.ink; filled: true }
}
