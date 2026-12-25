import QtQuick
import Quickshell.Widgets
import "settings"
import "facts.js" as Facts

// A feature's screenshot, cut to the room it's given; without one (or with pictures off) its icon
// on an M3E shape, always the same one for the same feature.
ClippingRectangle {
    id: pic
    property var f
    property real topRadius: 0
    property real bottomRadius: 0
    // there from the first frame, whatever Pictures is set to (the overview video's cards)
    property bool now: false
    readonly property bool shown: app.pictures || now
    readonly property bool has: shown && !!f.picture && shot.status !== Image.Error
    topLeftRadius: topRadius
    topRightRadius: topRadius
    bottomLeftRadius: bottomRadius
    bottomRightRadius: bottomRadius
    color: Colors.surface_container

    Image {
        id: shot
        visible: pic.has
        anchors.fill: parent
        asynchronous: !pic.now
        source: pic.shown && pic.f.picture ? "file://" + app.dotfiles + "/" + pic.f.picture : ""
        // drawn no bigger than it's shown, on a scaled screen too
        sourceSize.width: Math.ceil(Math.max(320, pic.width) * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { enabled: !pic.now; NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    }
    Cookie {
        visible: !pic.has
        anchors.centerIn: parent
        size: Math.min(96, pic.height * 0.6)
        shape: Facts.shapeOf(pic.f.id)
        icon: pic.f.icon
        color: Colors.primary_container
        ink: Colors.on_primary_container
    }
}
