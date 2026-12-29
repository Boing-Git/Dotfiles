import QtQuick

// M3E's slider as tall as the piece it fills: the handle a bar in a gap, standing out above and below,
// small inner corners beside it and a dot where it ends. `value` 0..1; `at(x)`: the value under x.
Item {
    id: level

    property real value: 0
    property string icon: ""
    property bool muted: false
    property bool held: false
    // the piece's own corners: the outer ones on the left, the inner ones on the right
    property real outer: 48
    property real inner: 12
    property real handle: 10
    property real over: 12
    property real iconSize: 28
    readonly property real gap: 6

    function at(x) { return Math.max(0, Math.min(1, (x - handle / 2) / Math.max(1, width - handle))) }

    property real shown: value
    Behavior on shown { enabled: !level.held; Move { ease: Ease.control } }
    readonly property real x0: (width - handle) * Math.max(0, Math.min(1, shown))
    readonly property color paint: muted ? Colors.outline : Colors.primary

    Rectangle {
        id: full
        width: Math.max(0, level.x0 - level.gap)
        height: parent.height
        topLeftRadius: Math.min(level.outer, width); bottomLeftRadius: Math.min(level.outer, width)
        topRightRadius: Math.min(4, width / 2); bottomRightRadius: Math.min(4, width / 2)
        color: level.paint
        Behavior on color { ColorAnimation { duration: Ease.fade } }
    }
    Rectangle {
        id: rest
        x: level.x0 + level.handle + level.gap
        width: Math.max(0, parent.width - x)
        height: parent.height
        topLeftRadius: Math.min(4, width / 2); bottomLeftRadius: Math.min(4, width / 2)
        topRightRadius: Math.min(level.inner, width); bottomRightRadius: Math.min(level.inner, width)
        color: Colors.secondary_container
        Rectangle {
            visible: rest.width > 34
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - 28
            width: 4; height: 4; radius: 2
            color: level.paint
        }
    }
    Rectangle {
        x: level.x0
        y: -level.over
        width: level.handle
        height: parent.height + 2 * level.over
        radius: width / 2
        color: level.paint
        scale: 1
        transform: Scale { origin.x: level.handle / 2; xScale: level.held ? 0.5 : 1; Behavior on xScale { Move { ease: Ease.control } } }
        Behavior on color { ColorAnimation { duration: Ease.fade } }
    }
    // the symbol stands in the full part, and steps over into the empty one when there's no room
    SymbolIcon {
        readonly property bool fits: full.width > level.iconSize + 36
        x: fits ? Math.max(18, level.outer / 2) : rest.x + 14
        anchors.verticalCenter: parent.verticalCenter
        text: level.icon
        size: level.iconSize
        filled: true
        color: fits ? (level.muted ? Colors.surface : Colors.on_primary) : Colors.on_secondary_container
        Behavior on x { Move { ease: Ease.control } }
    }
}
