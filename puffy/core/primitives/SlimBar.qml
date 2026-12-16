import QtQuick
import "../../theme"

// The OSDs' slim bar, as Droplet's: M3E's slider at 12 px, the level in primary, a gap either
// side of a 4 px handle, the rest in secondary container with a stop dot at its end. It lies
// along its longer side; `value` 0..1 grows rightwards, or upwards when it stands.
Item {
    id: root
    property real value: 0
    property color fill: Theme.primary          // the level, its handle and stop dot
    readonly property bool upright: height > width
    readonly property real len: upright ? height : width
    readonly property real thick: upright ? width : height
    readonly property real v: Math.max(0, Math.min(1, value))
    readonly property real cut: 4.6 + 2            // the gap and half the handle
    readonly property real at: v * len              // the handle's middle, from the low end

    // a stretch of the track from a to b (px from the low end), outer corners round, inner 2 px
    component Band: Rectangle {
        property real a: 0
        property real b: 0
        property bool low: true
        readonly property real outer: root.thick / 2
        readonly property real inner: Math.min(2, root.thick / 2)
        visible: b - a > 1
        x: root.upright ? 0 : a
        y: root.upright ? root.len - b : 0
        width: root.upright ? root.thick : b - a
        height: root.upright ? b - a : root.thick
        // the low end's corners are round, the ones by the handle nearly square
        topLeftRadius: root.upright ? (low ? inner : outer) : (low ? outer : inner)
        bottomLeftRadius: root.upright ? (low ? outer : inner) : (low ? outer : inner)
        topRightRadius: root.upright ? (low ? inner : outer) : (low ? inner : outer)
        bottomRightRadius: root.upright ? (low ? outer : inner) : (low ? inner : outer)
        antialiasing: true
    }
    Band { a: 0; b: root.at - root.cut; low: true; color: root.fill }
    Band { a: root.at + root.cut; b: root.len; low: false; color: Theme.secondary_container }

    // the stop dot at the 100% end, gone once the handle comes near
    Rectangle {
        readonly property real u: root.len - 3 - 2
        visible: u - 4 > root.at + root.cut
        width: 4; height: 4; radius: 2
        x: root.upright ? (root.thick - 4) / 2 : u - 2
        y: root.upright ? root.len - u - 2 : (root.thick - 4) / 2
        color: root.fill
    }
    // the handle, across the track
    Rectangle {
        width: root.upright ? root.thick + 12 : 4
        height: root.upright ? 4 : root.thick + 12
        radius: 2
        x: root.upright ? -6 : root.at - 2
        y: root.upright ? root.len - root.at - 2 : -6
        color: root.fill
        antialiasing: true
    }
}
