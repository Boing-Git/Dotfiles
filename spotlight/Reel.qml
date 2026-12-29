import QtQuick
import "motion.js" as Motion

// A column of cells that rolls one at a time, showing the one it's on: the items, and the types. Three
// cells take turns, however long the list. A long way off it doesn't roll past everything between: it sets off, and
// comes in on the last few.
//   Reel { count: list.length; cell: Component { Text { text: list[at].name } } }     (`at` is given)
Item {
    id: reel

    property int count: 0
    property Component cell: null
    // the one it's on, or on its way to
    property int index: 0
    // where it is: between two while it rolls
    readonly property real at: real_(Math.round(pos.value)) + pos.value - Math.round(pos.value)
    readonly property bool rolling: pos.running || held

    // ── a long way ── past `cut` the place v shows the item v + skip
    property int cut: 0
    property int skip: 0
    readonly property int near: 4
    function real_(v) { return skip > 0 ? (v <= cut ? v : v + skip) : skip < 0 ? (v >= cut ? v : v + skip) : v }
    // the places as they are again (no cut), wherever it is now
    function settle_() {
        if (skip === 0) return
        const v = Math.round(pos.value), off = pos.value - v, r = real_(v), speed = pos.velocity, ran = pos.running
        skip = 0
        pos.snap(r + off)
        pos.velocity = speed
        if (ran) pos.start()
    }

    SpringValue { id: pos; stiffness: Motion.springs.roll.stiffness; dampingRatio: Motion.springs.roll.dampingRatio; epsilon: 0.002; onSettled: reel.settle_() }

    function rollTo(i) {
        settle_()
        index = i
        const v = Math.round(pos.value), far = i - v
        if (Math.abs(far) > near) {
            const s = Math.sign(far)
            cut = v + s
            skip = far - s * near
            pos.to = i - skip
        } else pos.to = i
        if (pos.value !== pos.to) pos.start()
    }
    function jump(i) { skip = 0; index = i; pos.to = i; pos.snap(i) }
    // nothing further that way: it gives a little, and comes back
    function bump(d) { pos.kick(d * 7) }

    // ── by hand ── `drag` px from where it was taken hold of; letting go says which one it's nearest
    property bool held: false
    property real _from: 0
    function hold() { settle_(); held = true; pos.stop(); pos.velocity = 0; _from = pos.value }
    function drag(px) {
        const v = _from - px / Math.max(1, height), low = 0, high = Math.max(0, count - 1)
        // (past an end it follows less and less)
        pos.snap(v < low ? low - (1 - 1 / (1 + (low - v))) * 0.5 : v > high ? high + (1 - 1 / (1 + (v - high))) * 0.5 : v)
    }
    function letGo(speed) { held = false; return Math.max(0, Math.min(count - 1, Math.round(pos.value - speed / Math.max(1, height) * 0.14))) }

    clip: true
    Repeater {
        model: 3
        Loader {
            id: spot
            required property int modelData
            readonly property int first: Math.floor(pos.value)
            // (each keeps its place until it's out of sight, then takes the next one coming in)
            readonly property int v: first + ((modelData - first) % 3 + 3) % 3
            readonly property int item: reel.real_(v)
            property int at: Math.max(0, Math.min(reel.count - 1, item))
            width: reel.width
            height: reel.height
            y: (v - pos.value) * reel.height
            active: reel.count > 0
            visible: item >= 0 && item < reel.count && Math.abs(v - pos.value) < 1
            sourceComponent: reel.cell
        }
    }
}
