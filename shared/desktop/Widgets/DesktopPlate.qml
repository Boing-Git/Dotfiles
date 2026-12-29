import QtQuick
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/primitives/m3shapes.js" as M3

// What a desktop icon and an open folder stand on: a card, or one of M3E's shapes (`shape`, "" a card), solid,
// translucent or glass like every widget.
Item {
    id: plate
    property string shape: ""
    property real radius: 0
    property color color: Theme.panel
    property point place             // where it is in its window (for a shape's glass)
    readonly property string path: shape === "" ? "" : shapes.getPath(shape)
    readonly property Item glassScene: Vars.widgetGlass && shape !== "" ? QsWindow.window?.glassScene ?? null : null
    M3Shapes { id: shapes }
    // (some shapes are drawn smaller than their box: they fill it here)
    readonly property real fill: shape === "" ? 1 : 50 / Math.max(...M3.radii(shape, 72))

    Primitives.SquircleMask {
        anchors.fill: parent
        visible: plate.shape === ""
        radius: plate.radius
        glass: true
        color: Vars.tColor(plate.color, Vars.widgetOpacity, true)
    }
    Loader {
        id: glass
        anchors.centerIn: parent
        width: plate.width * plate.fill
        height: plate.height * plate.fill
        active: !!plate.glassScene && plate.glassScene.ready
        sourceComponent: Primitives.ShapeGlass { scene: plate.glassScene; place: Qt.point(plate.place.x + glass.x, plate.place.y + glass.y); path: plate.path }
    }
    Image {
        anchors.centerIn: parent
        width: plate.width * plate.fill
        height: plate.height * plate.fill
        visible: plate.shape !== "" && !(glass.item && glass.item.ready)
        sourceSize: Qt.size(width, height)
        mipmap: true
        opacity: Vars.isTranslucent(true) ? Vars.widgetOpacity : 1
        source: plate.shape === "" ? "" : `data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='${plate.path}' fill='rgb(${[plate.color.r, plate.color.g, plate.color.b].map(v => Math.round(v * 255))})'/></svg>`
    }
}
