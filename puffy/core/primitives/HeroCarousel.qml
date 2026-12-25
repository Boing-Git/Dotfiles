import QtQuick
import "../../theme"
import "../../mascot"

// M3E's hero-centered carousel, standing up (or lying along a top or bottom edge: `horizontal`): the current item (the hero) is the big one with the
// ring, the rest are small, and the hero rides to the middle (at the two ends it stays at the
// edge, so there's never empty space before the first or after the last). The item the pointer
// or the keys rest on for a second turns over and grows tall to show its back.
// Puffy's launcher (apps) and colour-scheme switcher (schemes) use it.
//   wheel / step(±1)   the next or previous item; at an end the column bumps
//   click              activated(index, itemData)
Item {
    id: root

    property var model
    // what an item shows (front) and its back once it has turned over; both are given
    // `parent.itemData` (the model's row), `parent.textAngle` and `parent.hero`
    property Component front
    property Component back
    // the item's colour; the hero's (an apps carousel's) is the accent
    property bool heroFill: true

    property int current: 0
    readonly property int count: rep.count
    // the item that has turned over (-1: none)
    property int flipIndex: -1
    // text stands on its side: 90 reads downward (the right edge), -90 upward (the left), 0 level
    property real textAngle: 90
    // the items run left to right instead of top to bottom (everything said of height below is
    // then the width)
    property bool horizontal: false
    readonly property real span: horizontal ? width : height

    property real itemSize: 64
    property real heroSize: 88
    // the neighbours' height while the hero is turned over
    property real squeezed: 40
    property real gap: 8
    property int dwell: 600

    signal activated(int index, var itemData)

    function step(n) {
        const next = Math.max(0, Math.min(count - 1, current + n));
        rest.stop();
        if (next === current) {
            // the end answers: the column bumps against it
            nudge.kick(-n * 420);
            return false;
        }
        current = next;
        Sounds.tick();
        flipIndex = -1;
        restOn(next);
        return true;
    }
    // back to the first item, nothing turned over (new results, a reopen)
    function reset() {
        flipIndex = -1;
        current = 0;
        restOn(0);
    }
    // a rest begins on item i (by the keys or an opening: the pointer has its own)
    function restOn(i) {
        rest.target = i;
        rest.byPointer = false;
        rest.restart();
    }
    // straight to an item, no glide (opening on the scheme in use)
    function jump(i) {
        reset();
        current = Math.max(0, Math.min(count - 1, i));
        scroll.snap(current);
        restOn(current);
    }
    function activateCurrent() {
        const it = rep.itemAt(current);
        if (it)
            activated(current, it.itemData);
    }

    onCountChanged: {
        if (current > count - 1)
            current = Math.max(0, count - 1);
        if (flipIndex > count - 1)
            flipIndex = -1;
    }

    // how long the items are at rest, end to end (a panel fits itself to it)
    readonly property real restLength: count > 0 ? heroSize + (count - 1) * (itemSize + gap) : 0

    // the layout: one continuous function of the scroll position, so every step glides
    readonly property real pos: scroll.value
    readonly property real flipT: grow.value
    readonly property real heroH: heroSize + (Math.max(heroSize, span - 2 * (squeezed + gap)) - heroSize) * flipT
    readonly property real smallH: itemSize + (squeezed - itemSize) * flipT
    function sizeAt(d) { return smallH + (heroH - smallH) * Math.max(0, 1 - Math.abs(d)); }
    function centreAt(d) { return d * (smallH + gap) + Math.sign(d) * (heroH - smallH) / 2 * Math.min(Math.abs(d), 1); }
    // the ends stay on the edges: the hero travels to the middle as the list scrolls on
    readonly property real shift: {
        if (count === 0)
            return 0;
        const top = span / 2 + centreAt(-pos) - sizeAt(-pos) / 2;
        if (top > 0)
            return -top;
        const bottom = span / 2 + centreAt(count - 1 - pos) + sizeAt(count - 1 - pos) / 2;
        return bottom < span ? span - bottom : 0;
    }

    SpringValue {
        id: scroll
        to: root.current
        stiffness: 800
        dampingRatio: Vars.reduceMotion ? 1 : 0.8
        epsilon: 0.001
    }
    SpringValue {
        id: grow
        to: root.flipIndex >= 0 ? 1 : 0
        stiffness: 380
        dampingRatio: Vars.reduceMotion ? 1 : 0.6
        epsilon: 0.001
    }
    SpringValue {
        id: nudge
        to: 0
        stiffness: 800
        dampingRatio: Vars.reduceMotion ? 1 : 0.5
        epsilon: 0.1
    }

    // a rest of `dwell` on one item turns it over (and makes it the hero)
    Timer {
        id: rest
        property int target: -1
        property bool byPointer: false
        interval: root.dwell
        onTriggered: {
            if (target < 0 || target >= root.count)
                return;
            root.current = target;
            root.flipIndex = target;
        }
    }
    // the pointer's last place: an item gliding under a still pointer isn't a rest on it
    property point _pointer: Qt.point(-1, -1)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property real acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y;
            while (Math.abs(acc) >= 120) {
                root.step(acc > 0 ? -1 : 1);
                acc -= Math.sign(acc) * 120;
            }
        }
    }

    Repeater {
        id: rep
        model: root.model

        delegate: Item {
            id: slot
            readonly property var itemData: typeof modelData !== "undefined" ? modelData : model
            property int idx: index
            readonly property real d: idx - root.pos
            readonly property real t: Math.max(0, 1 - Math.abs(d))
            readonly property bool hero: Math.abs(d) < 0.5
            readonly property bool flipped: idx === root.flipIndex

            // a reorder (new results) glides from the old place instead of jumping
            property int _was: -1
            property real slide: 0
            Component.onCompleted: _was = idx
            onIdxChanged: {
                if (_was < 0)
                    return;
                slideIn.stop();
                slide += (_was - idx) * (root.smallH + root.gap);
                _was = idx;
                slideIn.start();
            }
            NumberAnimation {
                id: slideIn
                target: slot
                property: "slide"
                to: 0
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialFast
            }

            // across the carousel, and along it (where it is along it: its middle)
            readonly property real across: root.itemSize + (root.heroSize - root.itemSize) * t
            readonly property real along: root.sizeAt(d)
            readonly property real at: root.span / 2 + root.centreAt(d) + root.shift + nudge.value + slide
            width: root.horizontal ? along : across
            height: root.horizontal ? across : along
            x: root.horizontal ? at - along / 2 : (root.width - across) / 2
            y: root.horizontal ? (root.height - across) / 2 : at - along / 2
            visible: at + along / 2 > -root.gap && at - along / 2 < root.span + root.gap
            z: hero ? 1 : 0

            // turning over: a spin about the upright axis, on its own spring so an item turning
            // back keeps going while the next one turns
            SpringValue {
                id: spin
                to: slot.flipped ? 180 : 0
                stiffness: 380
                dampingRatio: 0.6
                epsilon: 0.05
            }
            readonly property bool showBack: Vars.reduceMotion ? flipped : spin.value > 90

            Item {
                id: card
                anchors.fill: parent
                scale: press.value
                transform: Rotation {
                    origin.x: card.width / 2
                    origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: Vars.reduceMotion ? 0 : spin.value
                }

                SpringValue {
                    id: press
                    to: hit.pressed ? 0.94 : 1
                    value: 1
                    stiffness: 800
                    dampingRatio: Vars.reduceMotion ? 1 : 0.6
                    epsilon: 0.001
                }

                Rectangle {
                    id: body
                    anchors.fill: parent
                    radius: Math.min(width, height) * 0.3
                    antialiasing: true
                    // stays under the back while turned over, showing through it
                    opacity: slot.showBack && Vars.reduceMotion ? 0 : 1
                    color: root.heroFill && slot.hero ? Vars.tColorSelected(Theme.primary_container) : Vars.tColor(Theme.surface_container_high, Vars.componentOpacity)
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

                    Loader {
                        anchors.fill: parent
                        sourceComponent: root.front
                        property var itemData: slot.itemData
                        property real textAngle: root.textAngle
                        property bool hero: slot.hero
                    }
                }

                Rectangle {
                    id: backBody
                    anchors.fill: parent
                    radius: body.radius
                    antialiasing: true
                    opacity: slot.showBack ? 1 : 0
                    visible: opacity > 0
                    color: Qt.alpha(Theme.primary_container, Vars.backOpacity)
                    transform: Rotation {
                        origin.x: backBody.width / 2
                        origin.y: backBody.height / 2
                        axis { x: 0; y: 1; z: 0 }
                        angle: Vars.reduceMotion ? 0 : 180
                    }
                    Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

                    Loader {
                        anchors.fill: parent
                        active: slot.flipped || backBody.visible
                        sourceComponent: root.back
                        property var itemData: slot.itemData
                        property real textAngle: root.textAngle
                        property bool hero: slot.hero
                    }
                }

                // hover and press, over either side
                Rectangle {
                    anchors.fill: parent
                    radius: body.radius
                    color: Theme.on_surface
                    opacity: hit.pressed ? 0.10 : hit.containsMouse ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                // the hero's ring: Enter and the keys act on it
                FocusRing {
                    target: body
                    shown: slot.hero
                }
            }

            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: mouse => {
                    const p = hit.mapToItem(null, mouse.x, mouse.y);
                    if (p.x === root._pointer.x && p.y === root._pointer.y)
                        return;
                    root._pointer = p;
                    rest.target = slot.idx;
                    rest.byPointer = true;
                    rest.restart();
                }
                onExited: if (rest.byPointer && rest.target === slot.idx) rest.stop()
                onClicked: root.activated(slot.idx, slot.itemData)
            }
        }
    }
}
