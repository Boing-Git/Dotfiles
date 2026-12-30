import QtQuick
import "motion.js" as Motion

// One of the connected pieces (the bar's three, and those of the volume, a notification and the lock):
// a tile with corners of its own that arrives turning and leaves turning the other way, a moment
// after the piece before it. Reduce motion: it fades where it is.
//   Piece { slot: 0; here: bar.open; away: height; x: …; width: …; radii: [48, 12, 12, 48]; color: … }
Item {
    id: piece

    // its place in the row: arriving, the first sets off first; leaving, the last does
    property int slot: 0
    property int slots: 3
    property bool here: false
    // how far off it comes from (px, down; negative: from above. `aside`: to the right, negative: from the left), and how
    // far it turns on the way
    property real away: 1000
    property real aside: 0
    property real turn: Settings.turn

    property color color: "transparent"
    // top left, top right, bottom right, bottom left
    property var radii: [12, 12, 12, 12]
    property alias tile: tile
    default property alias content: inside.data

    // 0 in its place .. 1 out of sight
    readonly property real out: go.value
    readonly property bool gone: !here && go.value >= 1

    property int _way: -1
    SpringValue { id: go; to: 0; value: 1; stiffness: Motion.springs.arrive.stiffness; dampingRatio: Motion.springs.arrive.dampingRatio; epsilon: 0.0005 }
    NumberAnimation {
        id: leaving
        target: go; property: "value"; to: 1
        duration: Ease.calm ? Ease.fade : Ease.leave.duration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Ease.leave.bezier
    }
    Timer { id: wait; onTriggered: piece.here ? piece._arrive() : piece._leave() }
    onHereChanged: {
        wait.interval = Math.max(1, (here ? slot : slots - 1 - slot) * Ease.stagger)
        wait.restart()
    }
    Component.onCompleted: if (here) wait.restart()
    function _arrive() {
        leaving.stop()
        // (called back halfway out, it turns round and comes home the way it went)
        if (go.value > 0.98) { _way = -1; go.snap(1) }
        go.start()
    }
    function _leave() {
        go.stop()
        go.velocity = 0
        if (go.value < 0.02) _way = 1
        leaving.restart()
    }

    visible: out < 1
    opacity: Ease.calm ? Math.max(0, 1 - out) : 1
    transform: [
        Rotation { origin.x: piece.width / 2; origin.y: piece.height / 2; angle: Ease.calm ? 0 : piece.out * piece.turn * piece._way },
        Translate { x: Ease.calm ? 0 : piece.out * piece.aside; y: Ease.calm ? 0 : piece.out * piece.away }
    ]

    Rectangle {
        id: tile
        anchors.fill: parent
        antialiasing: true
        color: piece.color
        topLeftRadius: piece.radii[0]
        topRightRadius: piece.radii[1]
        bottomRightRadius: piece.radii[2]
        bottomLeftRadius: piece.radii[3]
        Behavior on color { ColorAnimation { duration: Ease.fade } }
        Behavior on topLeftRadius { Move { ease: Ease.corners } }
        Behavior on topRightRadius { Move { ease: Ease.corners } }
        Behavior on bottomRightRadius { Move { ease: Ease.corners } }
        Behavior on bottomLeftRadius { Move { ease: Ease.corners } }
    }
    Item { id: inside; anchors.fill: parent }
}
