import QtQuick
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives

// What every desktop widget has over it: in edit mode it wiggles, can be moved, and resized by its corner, and
// nothing in it reacts; a right-click has its menu. Put it last in the widget's box (its parent).
Item {
    id: frame
    required property string widget      // its name in Settings app → Widgets
    required property var panel          // its window
    required property var places         // its Settings: posX, posY and size
    property bool pinned: false          // it sits on the wallpaper's shape: it can't be moved
    property real below: 0               // kept free under it, px
    property real inset: 0               // its box is this much bigger than what's seen of it, at the corner
    property bool dodges: false          // growing (the lyrics open, more bars), it moves off its neighbours
    property size full: Qt.size(box.width, box.height)      // how big the box is, or is on its way to be
    property real rise: 0                // this much of it, at the top, stands over its place (the player's cover sticking out)
    readonly property Item box: parent
    readonly property string key: widget + "@" + (panel.screen ? panel.screen.name : "")
    readonly property real size: places.size
    // (the screen's size, not the window's: a window only just shown is still a small one)
    readonly property real maxX: panel.screen ? Math.max(0, panel.screen.width - full.width * size) : 9999
    readonly property real maxY: panel.screen ? Math.max(0, panel.screen.height - full.height * size - below) : 9999
    // where it stands: its place, as far as the screen goes (and out of the way of the shell's own pill)
    readonly property point clear: DesktopEdit.beside(panel.screen, places.posX + aside.x, places.posY + aside.y - rise * size, full.width * size, full.height * size)
    // (worked out from the size it is on its way to, once, and gone to in one slide as it grows: from the size it has,
    // it would be somewhere else on every frame)
    // (making way, its box's empty edge may go off the screen: what's seen of it stays on)
    readonly property real offX: aside.x ? inset * size : 0
    readonly property real offY: aside.y ? inset * size : 0
    readonly property real goalX: Math.max(-offX, Math.min(clear.x, maxX + offX))
    readonly property real goalY: Math.max(-offY, Math.min(clear.y, maxY + offY))
    readonly property bool slides: rest.width > 0 && !placing && !mover.pressed && !corner.pressed && !glideX.running && !glideY.running
    property bool placing: false
    property real homeX: goalX
    property real homeY: goalY
    Behavior on homeX { enabled: frame.slides; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on homeY { enabled: frame.slides; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

    // ── making way ── grown over a neighbour it wasn't on before, it stands as near as it can without
    property point aside: Qt.point(0, 0)
    property size rest: Qt.size(0, 0)       // how big it was where it was put
    onFullChanged: if (dodges) Qt.callLater(dodge)
    function dodge() {
        // (what's seen of it: its box's empty edge may well lie on a neighbour)
        const edge = inset * size, at = Qt.point(places.posX + edge, places.posY + edge)
        if (pinned || !panel.visible || rest.width === 0 || full.width <= rest.width && full.height - rise <= rest.height || DesktopEdit.over(key, at.x, at.y, rest.width * size - 2 * edge, rest.height * size - 2 * edge) > 0) { aside = Qt.point(0, 0); return }
        const free = DesktopEdit.free(key, at.x, at.y, full.width * size - 2 * edge, (full.height - rise) * size - 2 * edge)
        aside = Qt.point(free.x - at.x, free.y - at.y)
    }
    // (what it measures as it is made isn't it growing)
    Timer { interval: 1500; running: frame.panel.visible; onTriggered: frame.rest = Qt.size(frame.full.width, frame.full.height - frame.rise) }

    anchors.fill: parent
    z: 10

    Binding { target: frame.box; property: "transformOrigin"; value: Item.TopLeft }
    Binding { target: frame.box; property: "scale"; value: frame.size }
    Component.onCompleted: { box.transform = [turn]; const s = DesktopEdit.take(key); if (s) put(s); else note() }
    function note() { if (panel.screen) DesktopEdit.note(key, { x: Math.round(places.posX), y: Math.round(places.posY), size: size, w: Math.round(box.width), h: Math.round(box.height - rise) }) }
    readonly property string noted: [key, places.posX, places.posY, size, box.width, box.height].join()
    onNotedChanged: note()

    // ── the wiggle ── the bigger, the smaller the angle; each on its own beat
    readonly property real swing: Math.max(0.35, Math.min(1.2, 180 / Math.max(1, Math.max(width, height))))
    property real beat: 0
    Rotation { id: turn; origin.x: frame.width / 2; origin.y: frame.height / 2; angle: frame.swing * Math.sin(frame.beat) * DesktopEdit.go }
    NumberAnimation on beat {
        from: 0; to: Math.PI * 2
        duration: 260 + frame.widget.length * 9
        loops: Animation.Infinite
        running: DesktopEdit.on && !frame.pinned && !mover.pressed && !corner.pressed && !Vars.reduceMotion
        onRunningChanged: if (!running) frame.beat = 0
    }

    // ── its place ──
    property var from: null
    function spot() { return { x: Math.round(box.x), y: Math.round(box.y + rise * places.size), size: places.size } }
    function put(s) {
        placing = true
        aside = Qt.point(0, 0)
        rest = Qt.size(full.width, full.height - rise)
        places.size = s.size || 1
        places.posX = Math.round(s.x)
        places.posY = Math.round(s.y)
        placing = false
        if (!pinned) { glideX.restart(); glideY.restart() }
    }
    // (an animation, or a drag, ends the binding to its place: it's given back)
    NumberAnimation { id: glideX; target: frame.box; property: "x"; to: frame.goalX; duration: Vars.reduceMotion ? 0 : 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard
        onFinished: if (!frame.pinned) frame.box.x = Qt.binding(() => frame.homeX) }
    NumberAnimation { id: glideY; target: frame.box; property: "y"; to: frame.goalY; duration: Vars.reduceMotion ? 0 : 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard
        onFinished: if (!frame.pinned) frame.box.y = Qt.binding(() => frame.homeY) }
    function finish() {
        const g = DesktopEdit.grid, s = spot()
        if (g) { s.x = Math.round(s.x / g) * g; s.y = Math.round(s.y / g) * g }
        put(s)
        Sounds.play("tap")
        DesktopEdit.did(key, from, { x: places.posX, y: places.posY, size: places.size })
    }
    Connections { target: DesktopEdit; function onPlaced(key, s) { if (key === frame.key) { DesktopEdit.take(key); frame.put(s) } } }

    MouseArea {
        id: mover
        anchors.fill: parent
        visible: DesktopEdit.raised
        cursorShape: frame.pinned ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        drag.target: frame.pinned ? null : frame.box
        drag.threshold: 0
        drag.minimumX: 0
        drag.maximumX: frame.maxX
        drag.minimumY: 0
        drag.maximumY: frame.maxY
        onPressed: { glideX.stop(); glideY.stop(); frame.from = frame.spot() }
        onReleased: if (!frame.pinned) frame.finish()
    }

    // the corner: as big as the pointer pulls it. Small, on the corner that's seen, so what's in the widget stays in view
    Primitives.Squircle {
        anchors { right: parent.right; bottom: parent.bottom; margins: frame.inset }
        width: 24
        height: 24
        radius: 12
        scale: 1 / frame.size
        transformOrigin: Item.BottomRight
        visible: opacity > 0
        opacity: DesktopEdit.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        color: corner.pressed ? Theme.primary : Theme.secondary_container
        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        SymbolIcon { anchors.centerIn: parent; text: "open_in_full"; size: 14; rotation: 90; color: corner.pressed ? Theme.on_primary : Theme.on_secondary_container }
        MouseArea {
            id: corner
            anchors.fill: parent
            anchors.margins: -10
            cursorShape: Qt.SizeFDiagCursor
            preventStealing: true
            // where on it the pointer took hold: it stays under it
            property point hold
            readonly property real w: frame.box.width - frame.inset
            readonly property real h: frame.box.height - frame.inset
            onPressed: m => {
                frame.from = frame.spot()
                const p = mapToItem(frame.box.parent, m.x, m.y)
                hold = Qt.point(p.x - frame.box.x - w * frame.size, p.y - frame.box.y - h * frame.size)
            }
            onPositionChanged: m => {
                const p = mapToItem(frame.box.parent, m.x, m.y), x = p.x - hold.x - frame.box.x, y = p.y - hold.y - frame.box.y
                // (as far along the widget's own diagonal as the pointer is)
                frame.places.size = Math.max(0.7, Math.min(1.6, (x * w + y * h) / (w * w + h * h)))
            }
            onReleased: { frame.places.size = Math.round(frame.places.size * 50) / 50; frame.finish() }
            onDoubleClicked: { frame.places.size = 1; frame.finish() }
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        enabled: !DesktopEdit.raised
        onTapped: p => { const at = frame.mapToItem(frame.panel.contentItem, p.position.x, p.position.y); DesktopEdit.asked(frame.panel.screen, at.x, at.y, frame.widget, "main") }
    }
}
