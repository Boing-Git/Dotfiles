import QtQuick
import Quickshell
import Quickshell.Wayland
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/primitives/m3shapes.js" as M3
import "../desktop.js" as Desk

// A folder of the desktop, open where it stands, as on a phone: it grows out of its tile (DesktopIcons.qml) and
// goes back into it. A click opens what is in it, dragging one out takes it out of the folder. How it looks open
// (`style`) and how it opens (`opening`) are Settings app → Widgets → Desktop icons.
PanelWindow {
    id: root
    required property var desk
    required property var menu
    property string dir: ""          // the folder's tile ("" closed)
    property string path: ""         // the folder shown: that one, or one inside it
    property point at                // the middle of its tile
    property real go: 0              // what it stands on: 0 the tile, 1 open
    property real held: 0            // and then what is in it: 0 away, 1 there

    // Card, Circle, Cookie, Row, Full Screen
    readonly property string style: Vars.desktopFolderStyle
    readonly property string shape: ({ Circle: "Circle", Cookie: "12SidedCookie" })[style] || ""
    // Grow, Bloom (its things fly out one after another), Spin, Fade
    readonly property string opening: Vars.reduceMotion ? "Fade" : Vars.desktopFolderOpening
    readonly property bool fades: opening === "Fade"

    function openAt(name, x, y) {
        Sounds.play("open")
        at = Qt.point(x, y)
        path = dir = name
        current = -1
        leave.stop()
        come.restart()
        keys.forceActiveFocus()
    }
    property int current: -1         // the one the arrow keys are on
    onPathChanged: current = -1
    function close() { if (dir === "" || leave.running) return; Sounds.play("close"); come.stop(); leave.restart() }
    ParallelAnimation {
        id: come
        NumberAnimation { target: root; property: "go"; to: 1; duration: root.fades ? 120 : root.opening === "Spin" ? 420 : 300; easing.type: Easing.BezierSpline; easing.bezierCurve: root.fades ? Vars.customStandard : Vars.customExpressiveSpatialSlow }
        SequentialAnimation {
            // (that curve is there before half of its time; with reduced motion both fade in at once)
            PauseAnimation { duration: Vars.reduceMotion ? 0 : root.fades ? 120 : root.opening === "Spin" ? 180 : 130 }
            // (Bloom: its things take their turns, each easing by itself)
            NumberAnimation { target: root; property: "held"; to: 1; duration: root.opening === "Bloom" ? 380 : root.opening === "Spin" ? 260 : 150; easing.type: root.opening === "Bloom" ? Easing.Linear : Easing.BezierSpline; easing.bezierCurve: root.opening === "Spin" ? Vars.customEmphasizedDecelerate : Vars.customStandard }
        }
    }
    SequentialAnimation {
        id: leave
        NumberAnimation { target: root; property: "held"; to: 0; duration: root.opening === "Bloom" ? 160 : 90; easing.type: root.opening === "Bloom" ? Easing.Linear : Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
        NumberAnimation { target: root; property: "go"; to: 0; duration: root.fades ? 120 : 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
        onFinished: root.dir = root.path = ""
    }
    function up() { path = path.replace(/\/[^\/]*$/, "") }
    // it was renamed or binned
    Connections { target: root.desk; function onFilesChanged() { if (root.dir !== "" && !root.desk.files.some(f => f.name === root.dir)) root.close() } }

    visible: dir !== ""
    color: "transparent"
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    property alias glassScene: scene
    GlassScene { id: scene; widget: true; awake: root.visible }

    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.3 * Math.max(0, Math.min(1, root.go)) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: root.close() }

    DesktopList { id: list; path: root.path === "" ? "" : root.desk.pathOf(root.path) }

    Item {
        id: keys
        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: if (things.itemAt(root.current)) things.itemAt(root.current).use()
        Keys.onLeftPressed: root.current = Desk.step(card.plan.spots, root.current, -1, 0)
        Keys.onRightPressed: root.current = Desk.step(card.plan.spots, root.current, 1, 0)
        Keys.onUpPressed: root.current = Desk.step(card.plan.spots, root.current, 0, -1)
        Keys.onDownPressed: root.current = Desk.step(card.plan.spots, root.current, 0, 1)
    }

    Item {
        id: card
        readonly property int cellW: 108
        readonly property int cellH: 116
        readonly property int count: list.files.length + 1
        // (more than the rings hold: a card)
        readonly property string style: root.shape !== "" && count > Desk.RING_MOST ? "Card" : root.style
        readonly property string shape: style === root.style ? root.shape : ""
        readonly property bool round: shape !== ""
        readonly property bool full: style === "Full Screen"
        // how far in the shape comes at its thinnest
        readonly property real waist: round ? Math.min(...M3.radii(shape, 72)) / Math.max(...M3.radii(shape, 72)) : 1
        readonly property var plan: round ? Desk.rings(count, cellW, cellH)
            : Desk.rows(count, cellW, cellH, full ? Math.min(8, Math.max(1, Math.ceil(Math.sqrt(count * 2)))) : style === "Row" ? Math.min(count, Math.floor((root.width - 80) / cellW)) : Math.max(3, Math.min(4, count)))
        readonly property int above: round ? 0 : full ? 150 : 56
        readonly property int pad: round ? 0 : full ? 80 : 16

        readonly property real restX: full ? 0 : Math.max(12, Math.min(root.width - width - 12, root.at.x - width / 2))
        readonly property real restY: full ? 0 : Math.max(12, Math.min(root.height - height - 12, root.at.y - height / 2))
        readonly property real t: root.fades ? 1 : root.go
        width: full ? root.width : round ? plan.width / waist : Math.max(plan.width, style === "Row" ? 0 : 3 * cellW) + 2 * pad
        height: full ? root.height : round ? width : above + Math.min(4 * cellH, plan.height) + pad
        x: restX + (root.at.x - width / 2 - restX) * (1 - t)
        y: restY + (root.at.y - height / 2 - restY) * (1 - t)
        scale: 64 / width + (1 - 64 / width) * t
        rotation: root.opening === "Spin" ? -150 * (1 - t) : 0
        opacity: root.fades ? root.go : Math.min(1, root.go * 4)
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: if (card.full) root.close() }

        DesktopPlate {
            anchors.fill: parent
            shape: card.shape
            radius: card.full ? 0 : Vars.corner(28)
            place: Qt.point(card.restX, card.restY)
        }

        // its name: over its things, or in the middle of them
        Column {
            id: head
            readonly property bool inside: root.path !== root.dir
            x: card.round ? (card.width - width) / 2 : card.full ? card.pad : head.inside ? 56 : 24
            y: card.round ? (card.height - height) / 2 : card.full ? 72 : 20
            width: card.round ? 140 : card.width - x - 24 - (card.full ? card.pad - 24 : 0)
            opacity: root.held
            Primitives.IconButton {
                visible: card.round && head.inside
                anchors.horizontalCenter: parent.horizontalCenter
                icon: "arrow_back"
                Accessible.name: "Back"
                onClicked: root.up()
            }
            QsText {
                width: parent.width
                text: root.path.replace(/^.*\//, "")
                font.family: Vars.fontFamily
                font.pixelSize: card.full ? 32 : card.round ? 20 : 18
                setWeight: 700
                color: Theme.on_surface
                horizontalAlignment: card.round || card.full ? Text.AlignHCenter : Text.AlignLeft
                elide: Text.ElideRight
            }
        }
        Primitives.IconButton {
            visible: !card.round && head.inside
            opacity: root.held
            x: card.full ? card.pad : 8
            y: card.full ? 72 : 8
            icon: "arrow_back"
            Accessible.name: "Back"
            onClicked: root.up()
        }

        Flickable {
            id: view
            readonly property real tall: card.height - card.above - card.pad
            width: card.plan.width
            height: card.round ? card.plan.height : Math.min(tall, card.plan.height)
            x: card.round || card.full ? (card.width - width) / 2 : card.pad
            y: card.round ? (card.height - height) / 2 : card.above + (card.full ? Math.max(0, (tall - height) / 3) : 0)
            contentWidth: width
            contentHeight: card.plan.height
            opacity: root.opening === "Bloom" ? Math.min(1, root.held * 8) : root.held
            // (Spin: the last of the turn is theirs)
            rotation: root.opening === "Spin" ? -30 * (1 - root.held) : 0
            interactive: contentHeight > height
            clip: interactive
            boundsBehavior: Flickable.StopAtBounds

            Repeater {
                id: things
                // (the last one adds an app)
                model: ScriptModel { objectProp: "name"; values: list.read ? list.files.concat([{ name: "", dir: false }]) : [] }
                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool plus: modelData.name === ""
                    readonly property var spot: card.plan.spots[index] || Qt.point(0, 0)
                    // Bloom: from the tile's middle to its place, one a little after the other, slowing as it lands
                    readonly property real t: root.opening !== "Bloom" ? 1 : 1 - Math.pow(1 - Math.max(0, Math.min(1, root.held * 1.7 - 0.7 * index / card.count)), 3)
                    x: spot.x + (root.at.x - card.restX - view.x - width / 2 - spot.x) * (1 - t)
                    y: spot.y + (root.at.y - card.restY - view.y - 40 - spot.y) * (1 - t)
                    scale: 0.3 + 0.7 * t
                    opacity: Math.min(1, t * 3)
                    width: card.cellW
                    height: card.cellH
                    function use() {
                        if (plus) { root.menu.openAt(null, card.full ? root.width / 2 : card.x + card.width + 8, card.full ? 200 : card.y, root.path); root.menu.go("apps") }
                        else if (modelData.dir) root.path = face.name
                        else { root.desk.open(face); root.close() }
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: plus ? "Add apps" : face.label
                    Primitives.Squircle {
                        id: plate
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 8
                        width: 64
                        height: 64
                        radius: Vars.corner(20)
                        opacity: ghost.of === face ? 0 : 1
                        color: Theme.part(Theme.surface_container_high, false, true)
                        border.width: root.current === cell.index || root.menu.face === face ? 2 : 0
                        border.color: Theme.primary
                        scale: press.pressed ? 0.95 : press.containsMouse && !Vars.reduceMotion ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                        SymbolIcon { anchors.centerIn: parent; visible: cell.plus; text: "add"; size: 30; color: Theme.primary }
                        DesktopFace { id: face; anchors.fill: parent; visible: !cell.plus; home: root.desk.folder; name: cell.plus ? "" : root.path + "/" + cell.modelData.name; dir: cell.modelData.dir; radius: plate.radius }
                        Primitives.Squircle { anchors.fill: parent; radius: plate.radius; color: Qt.alpha(Theme.on_surface, press.pressed ? 0.1 : press.containsMouse ? 0.08 : 0); Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
                    }
                    QsText {
                        y: 80
                        width: parent.width - 8
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.plus ? "Add apps" : face.label
                        font.family: Vars.fontFamily
                        font.pixelSize: 12
                        setWeight: 600
                        color: cell.plus ? Theme.on_surface_variant : Theme.on_surface
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: press
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: ghost.of ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        property point from
                        property bool dropped: false
                        onPressed: m => { from = Qt.point(m.x, m.y); dropped = false }
                        onPositionChanged: m => {
                            if (!(m.buttons & Qt.LeftButton) || cell.plus) return
                            if (!ghost.of && Math.hypot(m.x - from.x, m.y - from.y) < 8) return
                            ghost.of = face
                            const p = mapToItem(null, m.x, m.y)
                            ghost.x = p.x - 32
                            ghost.y = p.y - 32
                        }
                        onReleased: {
                            if (!ghost.of) return
                            dropped = true
                            if (ghost.out) { root.desk.takeOut(face.name, ghost.x - 22, ghost.y - 8); Sounds.play("tap") }
                            ghost.of = null
                        }
                        onCanceled: ghost.of = null
                        onClicked: m => {
                            if (dropped) return
                            if (m.button === Qt.LeftButton) cell.use()
                            else if (!cell.plus) { const p = cell.mapToItem(null, cell.width, 8); root.menu.openAt(face, p.x, p.y, root.path) }
                        }
                        onDoubleClicked: {}
                    }
                }
            }
        }
    }

    // the one being dragged
    Primitives.Squircle {
        id: ghost
        property var of: null
        readonly property real px: x + 32 - card.x - card.width / 2
        readonly property real py: y + 32 - card.y - card.height / 2
        // (a full screen has no outside: its edges)
        readonly property bool out: !!of && (card.round ? Math.hypot(px, py) > card.width / 2 : Math.abs(px) > card.width / 2 - (card.full ? 60 : 0) || Math.abs(py) > card.height / 2 - (card.full ? 60 : 0))
        visible: !!of
        width: 64
        height: 64
        radius: Vars.corner(20)
        color: Theme.surface_container_high
        scale: 1.08
        DesktopFace { anchors.fill: parent; home: root.desk.folder; name: ghost.of ? ghost.of.name : ""; dir: !!ghost.of && ghost.of.dir; radius: ghost.radius }
    }
}
