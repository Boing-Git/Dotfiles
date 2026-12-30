import QtQuick
import QtQuick.Shapes
import "../core/primitives/m3shapes.js" as M3
import "../popups/music.js" as MusicPath

// A cover cut to an outline that is `t` of the way from the player's (`from`, on a 0..100 grid; "" a
// circle) to a rounded square: what flies in AlbumWallpaper.qml, and what rests there.
Item {
    id: root
    property string source: ""
    property string from: ""
    property real t: 1
    property real zoom: 1            // the picture's size in it: the players' is bigger, for the music to stretch it
    property bool upright: false     // the picture stays upright while the outline turns
    readonly property bool ready: small.status === Image.Ready

    readonly property int points: 72
    readonly property var start: M3.radii(from || "Circle", points)
    readonly property var end: M3.radii("Square", points)

    // (the size the players load it at: already there when it takes off; the sharp one follows)
    Image { id: small; source: root.source; sourceSize: Qt.size(384, 384); fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; visible: false }
    Image { id: big; source: root.source; sourceSize: Qt.size(1024, 1024); fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; visible: false }

    Shape {
        anchors.fill: parent
        visible: root.ready
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: "transparent"
            fillItem: big.status === Image.Ready ? big : small
            readonly property real tw: Math.max(1, fillItem.implicitWidth)
            readonly property real th: Math.max(1, fillItem.implicitHeight)
            readonly property real fit: Math.max(root.width / tw, root.height / th) * Math.max(1.01, root.zoom)   // (a hair bigger than its outline: exactly as big, its edge shows as a line)
            fillTransform: PlanarTransform.fromRotate(root.upright ? -root.rotation : 0, root.width / 2, root.height / 2)
                .times(PlanarTransform.fromAffineMatrix(fit, 0, 0, fit, (root.width - tw * fit) / 2, (root.height - th * fit) / 2))
            scale: Qt.size(root.width / 100, root.height / 100)
            PathSvg { path: root.t <= 0 && root.from ? root.from : MusicPath.blob(50, 50, 1, [0], 0, root.points, root.start.map((r, i) => r + (root.end[i] - r) * root.t)) }
        }
    }
}
