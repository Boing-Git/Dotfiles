import QtQuick

// What a panel's list does, however it's laid out: Rows.qml one under another, Tiles.qml side by side. The mouse
// picks one; the keys step in (`enter`), walk them and press.
Item {
    id: list

    property var rows: []
    property var none: ({ icon: "", text: "" })
    // the one the keys are on (-1: they're on the bar)
    property int at: -1
    // one that asks before it does it: pressed once
    property string sure: ""
    property int columns: 1
    // how high all of it is: the panel takes its height from this
    property real high: 0
    signal done(bool goes)
    // the keys are wanted back (a password was given, or left)
    signal keysBack()
    // for the layout: show number i; nothing further that way
    signal reveal(int i)
    signal bumped(int d)

    readonly property var byKey: { const o = {}; for (const r of rows) o[r.key] = r; return o }
    // they change under the keys (one more notification, a network getting stronger): they stay on the
    // one they were on, and when that one's gone, where it was
    property string atKey: ""
    onAtChanged: atKey = at >= 0 && at < rows.length ? rows[at].key : ""
    onRowsChanged: {
        if (at < 0) return
        const i = rows.findIndex(r => r.key === atKey)
        at = i >= 0 ? i : Math.min(at, rows.length - 1)
        atKey = at >= 0 ? rows[at].key : ""
    }

    function enter() { if (rows.length === 0) return false; at = Math.max(0, rows.findIndex(r => r.on)); reveal(at); return true }
    function leave() { at = -1; sure = "" }
    function moveTo(n, d) {
        if (n === at) { bumped(d); return }
        at = n
        sure = ""
        Sounds.tick()
        reveal(at)
    }
    // ↑ ↓: a line further. From the last whole line into a shorter one: its last
    function step(d) {
        const n = at + d * columns, last = rows.length - 1
        moveTo(n < 0 ? at : n <= last ? n : Math.floor(at / columns) < Math.floor(last / columns) ? last : at, d)
    }
    // ← →: along the line; ← from its start goes back to the bar
    function side(d) {
        if (d < 0 && at % columns === 0) { leave(); return }
        if (columns > 1) moveTo(Math.min(rows.length - 1, at + d), d)
    }
    function press(r) {
        if (!r || r.ask) return
        if (r.sure && sure !== r.key) { sure = r.key; unsure.restart(); Sounds.play("tap"); return }
        sure = ""
        Sounds.play(r.sound || "tap")
        r.act()
        done(!!r.go)
    }
    function more(r) {
        if (!r || !r.more) return
        const k = r.key + "/more"
        if (r.more.sure && sure !== k) { sure = k; unsure.restart(); Sounds.play("tap"); return }
        sure = ""
        Sounds.play("away")
        r.more.act()
    }
    Timer { id: unsure; interval: 4000; onTriggered: list.sure = "" }

    // ── nothing in it ──
    readonly property real emptyHigh: nothing.implicitHeight + 40
    Column {
        id: nothing
        anchors.centerIn: parent
        width: parent.width - 40
        spacing: 10
        visible: opacity > 0
        opacity: list.rows.length === 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Ease.fade } }
        SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: list.none.icon; size: 44; filled: true; color: Colors.on_surface_variant }
        SmoothText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: list.none.text; font.pixelSize: 14; font.weight: 600; color: Colors.on_surface_variant }
    }
}
