import QtQuick

// Droplet's toolbar for the screenshot tool (Dial-E's, through droplet/dial-e: shell.qml hands
// it over as the tool's `dropBar`): its buttons are Droplet's own drops. A little seed sits on
// the rectangle's edge (under it; over it when there's no room; just inside its bottom edge
// when it fills the screen), and Close, Whole screen and Take (a bigger one)
// bud out of it on necks of liquid, in a shallow arc, each with its name and its key under it.
// They glide after the rectangle as it moves, step back while it's dragged, swell and wobble
// under the mouse, and light up when clicked. The keys still work (Enter takes).
Item {
    id: root
    anchors.fill: parent

    // the screenshot tool (set as this is made)
    property var tool: null

    // ── settings ── px
    // the seed and a drop's radius; from one drop to the next; how far out from the seed the
    // middle drop is (the end ones `bend` further; opening upwards, its name is between it and
    // the seed, so `outUp`); the seed from the rectangle's edge
    readonly property real seedR: 12
    readonly property real dropR: 30
    readonly property real spacing: 96
    readonly property real outDown: 70
    readonly property real outUp: 90
    readonly property real bend: 16
    readonly property real edgeGap: 22
    // the room the row needs past the seed, its names included
    readonly property real tall: outUp + bend + dropR * 2.4 + 36

    readonly property rect sel: tool ? tool.selection : Qt.rect(0, 0, 0, 0)
    readonly property real sw: tool ? tool.screenW : width
    readonly property real sh: tool ? tool.screenH : height
    readonly property bool down: sel.y + sel.height + edgeGap + tall <= sh
    readonly property real half: spacing * (keys.length - 1) / 2 + dropR * 1.2 + 16
    readonly property real seedX: Math.max(half, Math.min(sw - half, sel.x + sel.width / 2))
    readonly property real seedY: down ? sel.y + sel.height + edgeGap
        : sel.y - edgeGap - tall >= 0 ? sel.y - edgeGap
        : sel.y + sel.height - edgeGap
    // drop i's place: along the row, the end ones a little further out
    function spot(i) {
        const k = i - (keys.length - 1) / 2, d = (down ? outDown : outUp) + bend * k * k / 4
        return Qt.point(seedX + k * spacing, seedY + (down ? d : -d))
    }

    readonly property var keys: ["close", "whole", "take"]
    function nodeFor(key) {
        const whole = !!tool && tool.whole
        if (key === "close") return { label: "Close", note: "Esc", icon: "close", leaf: true }
        if (key === "whole") return { label: whole ? "Selection" : "Whole screen", note: "F", icon: whole ? "fullscreen_exit" : "fullscreen", leaf: true, on: whole }
        return { label: "Take", note: "Enter", icon: "photo_camera", leaf: true, big: true }
    }
    function run(key) {
        if (key === "close") tool.close()
        else if (key === "whole") tool.toggleWhole()
        else tool.shoot()
    }

    // (only the stepping back is eased here: `shown` is on its own way already)
    property real dim: tool && tool.selecting ? 0.4 : 1
    opacity: tool ? tool.shown * dim : 0
    Behavior on dim { NumberAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }

    // the glass they're made of, in the Liquid Glass design (Glass.qml)
    Glass { id: pane; anchors.fill: parent }

    // the necks under every drop
    Item { id: links; anchors.fill: parent }
    Item {
        anchors.fill: parent
        readonly property Item linkLayer: links
        readonly property Item glass: pane

        Bubble {
            id: seed
            node: ({ label: "", icon: "hub", leaf: false })
            r: root.seedR
            role: "seed"
            fixedSize: true
            toX: root.seedX
            toY: root.seedY
        }
        Repeater {
            model: root.keys
            Bubble {
                id: b
                required property string modelData
                required property int index
                readonly property point at: root.spot(index)
                node: root.nodeFor(modelData)
                from: seed
                r: root.dropR * (node.big ? 1.2 : 1)
                toX: at.x
                toY: at.y
                delay: index * 38
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onContainsMouseChanged: b.hot = containsMouse
                    // (closing and taking have the tool's own sounds)
                    onClicked: { if (b.modelData === "whole") Sounds.play("tap"); b.flash(); root.run(b.modelData) }
                }
            }
        }
    }
}
