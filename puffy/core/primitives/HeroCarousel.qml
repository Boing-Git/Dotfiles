import QtQuick
import "../../theme"
import "../../mascot"

// M3E's hero-centered carousel, standing up (or lying along a top or bottom edge: `horizontal`): the
// row's middle item is the big one, the rest are small (at the two ends the big one stays at the
// edge, so there's never empty space before the first or after the last). The item the pointer
// or the keys rest on for a moment turns over and grows long to show its back.
// Puffy's launcher (apps, and every tool's rows) and colour-scheme switcher (schemes) use it, and
// it's got round as the wallpaper switcher's grid is:
//   wheel, drag, flick   scroll it; at an end it bumps
//   hover                the item under the pointer is the current one: it has the ring, and Enter
//                        and the keys go on from it
//   click                activated(index, itemData); a right click: dismissed(index, itemData)
//   the keys             once it has them (enter(±1), from the search): the arrows and vim's step,
//                        Enter and Space activate, Delete and Backspace dismiss, the way back to the
//                        search (or any letter) wants the search, Escape
Item {
    id: root

    property var model
    // what an item shows (front) and its back once it has turned over; both are given
    // `parent.itemData` (the model's row), `parent.textAngle` and `parent.hero`
    property Component front
    property Component back
    // the item's colour; the hero's (an apps carousel's) is the accent
    property bool heroFill: true
    // the front is a picture that fills the item: nothing of the carousel's behind or over it (it answers
    // `parent.hovered` itself), and the ring only while the keys are here
    property bool bare: false

    // the item with the ring, which Enter takes, and the one the row is scrolled to: the same one,
    // but for an item only hovered (scrolling to it would put the next under the pointer, then the
    // next, and run away)
    property int current: 0
    property int centre: 0
    readonly property int count: rep.count
    // the item that has turned over (-1: none)
    property int flipIndex: -1
    // text stands on its side: 90 reads downward (the right edge), -90 upward (the left), 0 level
    property real textAngle: 90
    // the items run left to right instead of top to bottom (everything said of height below is
    // then the width)
    property bool horizontal: false
    // (less 2 px at each end: the ring stands out by that)
    readonly property real span: (horizontal ? width : height) - 4
    // the way the search lies: that key goes back to it
    property string searchSide: "up"

    property real itemSize: 64
    property real heroSize: 88
    // the neighbours' height while the hero is turned over
    property real squeezed: 40
    // how thick every item is across the row (0: the hero as thick as it is long, the rest less)
    property real thick: 0
    property real gap: 8
    property int dwell: 600

    signal activated(int index, var itemData)
    signal dismissed(int index, var itemData)
    // the keys want the search back, with what was typed ("" for a mere arrow)
    signal searchWanted(string typed)
    signal escaped()

    // the next item (1) or the one before (-1), counted from the current one unless `from` is given
    function step(n, from) {
        const at = from === undefined ? current : from;
        const next = Math.max(0, Math.min(count - 1, at + n));
        rest.stop();
        if (next === at) {
            // the end answers: the column bumps against it
            nudge.kick(-n * 420);
            return false;
        }
        Sounds.tick();
        goTo(next);
        return true;
    }
    function goTo(i) {
        current = centre = Math.max(0, Math.min(count - 1, i));
        const it = rep.itemAt(current);
        // (a row that is its words, an answer or a sum, is turned over from the start)
        flipIndex = it && it.itemData.words === true ? current : -1;
        restOn(current);
    }
    // new results, a reopen: the first item (or the one given), and where the pointer is isn't a move
    function reset(i) {
        _pointer = Qt.point(-1, -1);
        goTo(i || 0);
    }
    // the keys come here from the search, on to the next item (1) or the one before (-1)
    function enter(n) {
        forceActiveFocus();
        step(n);
    }
    // a rest begins on item i (by the keys or an opening: the pointer has its own)
    function restOn(i) {
        rest.target = i;
        rest.byPointer = false;
        rest.restart();
    }
    // straight to an item, no glide (opening on the scheme in use)
    function jump(i) {
        reset(i);
        scroll.snap(current);
    }
    function activateCurrent() {
        const it = rep.itemAt(current);
        if (it)
            activated(current, it.itemData);
    }

    Keys.onPressed: event => {
        const way = ({ [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down" })[event.key] || VimKeys.way(event);
        if (way === searchSide || (way === "up" && !horizontal && current === 0))
            searchWanted("");
        else if (way !== "")
            step(way === "right" || way === "down" ? 1 : -1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
            activateCurrent();
        else if (event.key === Qt.Key_Escape)
            escaped();
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            if (count > 0)
                dismissed(current, rep.itemAt(current).itemData);
            else
                searchWanted("");
        } else if (event.text >= " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            searchWanted(event.text);
        else
            return;
        event.accepted = true;
    }

    onCountChanged: {
        const last = Math.max(0, count - 1);
        current = Math.min(current, last);
        centre = Math.min(centre, last);
        if (flipIndex > last)
            flipIndex = -1;
    }

    // how long the items are at rest, end to end (a panel fits itself to it)
    readonly property real restLength: count > 0 ? heroSize + (count - 1) * (itemSize + gap) : 0

    // the layout: one continuous function of the scroll position, so every step glides
    readonly property real pos: scroll.value
    readonly property real flipT: grow.value
    readonly property real heroH: heroSize + (Math.max(heroSize, span - Math.min(2, count - 1) * (squeezed + gap)) - heroSize) * flipT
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
        to: drag.active ? drag.at : root.centre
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
            root.current = root.centre = target;
            root.flipIndex = target;
        }
    }
    // the pointer's last place: an item gliding under a still pointer isn't hovered
    property point _pointer: Qt.point(-1, -1)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property real acc: 0
        onWheel: wheel => {
            const a = wheel.angleDelta;
            acc += Math.abs(a.x) > Math.abs(a.y) ? a.x : a.y;
            while (Math.abs(acc) >= 120) {
                root.step(acc > 0 ? -1 : 1, root.centre);
                acc -= Math.sign(acc) * 120;
            }
        }
    }

    // a drag carries the row along; let go in a flick, it goes on as far as its speed takes it
    DragHandler {
        id: drag
        target: null
        xAxis.enabled: root.horizontal
        yAxis.enabled: !root.horizontal
        readonly property real pitch: root.itemSize + root.gap
        property real from: 0
        property real at: 0
        property double moved: 0   // when it last did, in ms
        onActiveChanged: {
            if (active) {
                from = at = root.pos;
                rest.stop();
                root.flipIndex = -1;
                return;
            }
            // (held still before it's let go: no flick, though the last speed is still written there)
            const most = Date.now() - moved > 80 ? 0 : Vars.maximumFlickVelocity;
            const v = Math.max(-most, Math.min(most, root.horizontal ? centroid.velocity.x : centroid.velocity.y));
            scroll.velocity = -v / pitch;
            root.goTo(Math.round(at - v * Math.abs(v) / (2 * Vars.flickDeceleration) / pitch));
        }
        onActiveTranslationChanged: {
            if (!active)
                return;
            moved = Date.now();
            const to = from - (root.horizontal ? activeTranslation.x : activeTranslation.y) / pitch;
            const inside = Math.max(0, Math.min(root.count - 1, to));
            // (past an end it gives a third of the way)
            at = inside + (to - inside) / 3;
            scroll.snap(at);
            const near = Math.round(inside);
            if (near !== root.current)
                Sounds.tick();
            root.current = root.centre = near;
        }
    }

    // how many items either side of the middle one are built: as many as show at most, so a tool's
    // hundreds of rows open at once
    readonly property int _reach: Math.ceil(span / (squeezed + gap)) + 1
    readonly property int _middle: Math.round(pos)

    Repeater {
        id: rep
        model: root.model

        delegate: Item {
            id: slot
            readonly property var itemData: typeof modelData !== "undefined" ? modelData : model
            property int idx: index
            readonly property bool near: Math.abs(idx - root._middle) <= root._reach
            readonly property real d: near ? idx - root.pos : 1
            readonly property real t: Math.max(0, 1 - Math.abs(d))
            readonly property bool hero: idx === root.current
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
            readonly property real across: root.thick > 0 ? root.thick : root.itemSize + (root.heroSize - root.itemSize) * t
            readonly property real along: near ? root.sizeAt(d) : 0
            readonly property real at: near ? 2 + root.span / 2 + root.centreAt(d) + root.shift + nudge.value + slide : 0
            width: root.horizontal ? along : across
            height: root.horizontal ? across : along
            x: root.horizontal ? at - along / 2 : (root.width - across) / 2
            y: root.horizontal ? (root.height - across) / 2 : at - along / 2
            visible: near && at + along / 2 > -root.gap && at - along / 2 < root.span + root.gap
            z: hero ? 1 : 0

            Loader {
                anchors.fill: parent
                active: slot.near
                sourceComponent: Item {
                    id: card

                    // turning over: a spin about the upright axis, on its own spring so an item turning
                    // back keeps going while the next one turns
                    SpringValue {
                        id: spin
                        to: slot.flipped ? 180 : 0
                        stiffness: 380
                        dampingRatio: 0.6
                        epsilon: 0.05
                    }
                    // the side that shows; the other isn't drawn
                    readonly property bool showBack: Vars.reduceMotion ? slot.flipped : spin.value > 90

                    Item {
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

                        Squircle {
                            id: body
                            anchors.fill: parent
                            radius: Vars.corner(Math.min(width, height) * 0.3)
                            antialiasing: true
                            opacity: card.showBack ? 0 : 1
                            color: root.bare ? "transparent" : root.heroFill && slot.hero ? Theme.picked(Theme.primary_container) : Theme.part(Theme.surface_container_high)
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

                            Loader {
                                anchors.fill: parent
                                sourceComponent: root.front
                                property var itemData: slot.itemData
                                property bool hovered: hit.containsMouse
                                property real textAngle: root.textAngle
                                property bool hero: slot.hero
                            }
                        }

                        Squircle {
                            id: backBody
                            anchors.fill: parent
                            radius: body.radius
                            antialiasing: true
                            opacity: card.showBack ? 1 : 0
                            visible: opacity > 0
                            color: Theme.picked(Theme.primary_container)
                            transform: Rotation {
                                origin.x: backBody.width / 2
                                origin.y: backBody.height / 2
                                axis { x: 0; y: 1; z: 0 }
                                angle: Vars.reduceMotion ? 0 : 180
                            }
                            Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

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
                        Squircle {
                            anchors.fill: parent
                            visible: !root.bare
                            radius: body.radius
                            color: Theme.on_surface
                            opacity: hit.pressed ? 0.10 : hit.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                        }

                        // the current one's ring: Enter and the keys act on it
                        FocusRing {
                            target: body
                            shown: slot.hero && (!root.bare || root.activeFocus)
                        }
                    }

                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: mouse => {
                            const p = hit.mapToItem(null, mouse.x, mouse.y), was = root._pointer;
                            if (hit.pressed || Math.abs(p.x - was.x) + Math.abs(p.y - was.y) < 1)
                                return;
                            root._pointer = p;
                            if (was.x < 0)
                                return;
                            root.current = slot.idx;
                            rest.target = slot.idx;
                            rest.byPointer = true;
                            rest.restart();
                        }
                        onExited: if (rest.byPointer && rest.target === slot.idx) rest.stop()
                        onClicked: mouse => mouse.button === Qt.RightButton ? root.dismissed(slot.idx, slot.itemData) : root.activated(slot.idx, slot.itemData)
                    }
                }
            }
        }
    }
}
