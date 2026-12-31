import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "motion.js" as Motion
import "search.js" as Search

// The bar: three connected pieces, 2 px apart. Nothing in it is cut to fit: each piece takes its size and shape from
// what it holds (a wallpaper its own ratio, a list its rows, a name its letters), and the others make room. The left
// one is the search field, and turns into the control of what's picked: a slider, a switch, a list. The middle one
// rolls through the items, the right one through the types. Type and the items roll to the best match; scroll, drag or
// use the arrows to go one at a time.
//
//   type         find it                      Enter, or a click on the item   use it
//   ↑ ↓          the item before, after       Tab, Page Up / Down             the type before, after
//   ← →          a slider's level; → goes into a list, ← comes out of it (↑ ↓ and Enter there, Delete for a row's button)
//   Space        a switch                     Esc, or a click beside it       away
//
// It keeps the keys for as long as it's open, whatever the mouse does: Hyprland drops a pressed mouse
// button when a window lets go of the keys, and a slider would stop where it was pressed.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "spotlight"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // (closed, and while it leaves, the mouse goes through it)
    mask: Region { width: win.open ? win.width : 0; height: win.open ? win.height : 0 }

    // ── settings ── the design's own numbers, in px
    readonly property real high: 96
    readonly property real gap: 2
    readonly property real widest: 640
    readonly property real side: 104
    readonly property real sideSmall: 92        // beside a list
    readonly property real namesTo: 210         // a name's piece, at most, and how a thing stands (a network's name):
    readonly property real statesTo: 290        // longer, and they go on on the next line
    readonly property real listWide: 428        // a list's piece, at least (the music's and long words make it wider)
    readonly property real listTo: 640          // and no higher than this: past it, it scrolls
    readonly property real pictureShare: 0.13   // a wallpaper takes this much of the screen, whatever its shape
    readonly property real pictureSearch: 196   // the search field beside it, at least
    readonly property real round: 48            // the bar's outer corners, the inner ones, and one pressed
    readonly property real tight: 12
    readonly property real pressed: 30
    readonly property real big: 36              // a list's and a picture's
    readonly property int landing: 180          // ms on an item before the field turns into its control,
    readonly property int typing: 450           // and after a letter: the next one may come
    readonly property int sameWord: 1500        // a letter this soon after the last one goes on with the word
    readonly property int hints: 4              // the line under the bar: the first few times

    // ── what it's on ──
    property bool open: false
    property int cur: 0
    property string stay: ""
    readonly property var items: Items.list
    readonly property var item: items[Math.max(0, Math.min(items.length - 1, cur))] || ({ key: "", name: "", type: "App", mode: "text", icon: "apps" })
    // (`stay`: its key, for when the list changes under it)
    // what the field is now: it follows the item a moment later
    property string mode: "text"
    property bool typed: false                  // it came here by typing
    property bool missed: false                 // nothing matches what was typed
    property string doing: ""                   // "Opening…", for a moment
    readonly property bool panel: mode === "panel"
    readonly property bool picture: !!item.file
    // as high as what's in it, and no higher than the screen has room for
    readonly property real panelFits: {
        const view = item.view, room = Math.min(listTo, stage.room) - 72
        return 72 + Math.max(96, view === "media" ? media.high : view === "ask" ? Math.min(ask.high, room) : lister.cut(room))
    }

    // the types' own symbols, in their order (Items.types)
    readonly property var typeIcons: ["apps", "tune", "widgets", "wallpaper"]
    function faceOf(i) { return i ? Object.assign({ name: i.name, icon: i.icon, image: i.image || "" }, i.look ? i.look() : {}) : { name: "", icon: "", image: "" } }
    function stateOf(i) { return i.state ? i.state() : i.on ? (i.on() ? "On" : "Off") : "" }
    // the third piece's second line
    readonly property string status: doing !== "" ? doing : missed ? (item.key === "ask" ? "Enter asks" : "No match") : stateOf(item)

    // and the small symbol beside it
    readonly property string mark: doing !== "" ? "hourglass_top" : missed ? (item.key === "ask" ? "auto_awesome" : "search_off")
        : item.mark ? item.mark() : item.on ? (item.on() ? "check" : "close") : item.file ? (status === "Applied" ? "check" : "format_paint") : item.run ? "arrow_outward" : ""

    // the list changed under it (apps read, wallpapers found): it stays on the same thing
    onItemsChanged: {
        if (items.length === 0) return
        // (while you're typing it's what you typed that counts: the best match may only be there now)
        const b = typed && field.text !== "" ? Search.best(items, field.text) : -1
        if (b >= 0) {
            if (missed) { missed = false; go(b, true) }
            else { stay = items[b].key; if (b !== cur) { cur = b; reel.jump(b) } }
            return
        }
        const i = Items.indexOf(stay)
        if (i >= 0 && i !== cur) { cur = i; reel.jump(i) }
        else if (i < 0 && cur >= items.length) { cur = Math.max(0, items.length - 1); reel.jump(cur); land(false) }
        else if (i < 0 && item) stay = item.key
    }

    // ── going to an item ──
    function go(i, byTyping) {
        if (i < 0 || i >= items.length) return
        const was = item
        typed = !!byTyping
        if (!byTyping) { field.text = ""; missed = false }
        if (i === cur) { land(typed); return }
        cur = i
        stay = items[i].key
        // (coming in from another kind of thing only shows the picture there: your wallpaper isn't changed in passing)
        among = !!was.file && !!items[i].file
        reel.rollTo(i)
        Sounds.tick()
        if (was.type === "Wallpaper" && items[i].type !== "Wallpaper") Items.settle()
        land(typed)
    }
    property bool among: false
    function land(byTyping) {
        leaveList()
        doing = ""
        settle.interval = byTyping ? typing : landing
        settle.restart()
    }
    Timer {
        id: settle
        onTriggered: {
            if (!win.open) return
            const it = win.item
            Items.seen = it.key
            if (win.missed) { win.mode = "text"; return }
            win.mode = it.mode
            if (it.view === "ask") { Asker.wake(); if (!win.typed) ask.take() }
            else field.forceActiveFocus()
            if (it.file && win.among && !win.typed && Settings.liveWallpaper) Items.show(it.file)
        }
    }

    function step(d) {
        const i = cur + d
        if (i < 0 || i >= items.length) { reel.bump(d); return }
        go(i)
    }
    function stepType(d) {
        const k = Items.types.indexOf(item.type) + d
        if (k < 0 || k >= Items.types.length || Items.firstOf(Items.types[k]) < 0) { types.bump(d); return }
        go(startOf(Items.types[k]))
    }
    // a type's first item; of the wallpapers, the one that's up, so passing by changes nothing
    function startOf(type) {
        const up = type === "Wallpaper" ? items.findIndex(i => i.file && Items.isUp(i)) : -1
        return up >= 0 ? up : Items.firstOf(type)
    }

    // ── typing ──
    property real typedAt: 0
    function search() {
        // (typed over a slider or a list, onto a word you can't see any more: if together they're nothing, it's a new word)
        if (mode !== "text" && field.text.length > 1 && Search.best(items, field.text) < 0) field.text = field.text.slice(-1)
        typedAt = Date.now()
        doing = ""
        mode = "text"
        leaveList()
        const i = Search.best(items, field.text)
        if (i >= 0) { missed = false; go(i, true); return }
        if (Search.plain(field.text) === "") { missed = false; settle.stop(); return }
        // nothing by that name: the AI may know, so it's what Enter goes to
        if (!missed) { shaker.kick(Ease.calm ? 0 : Ease.kick(9)); Sounds.play("wrong") }
        missed = true
        const a = Items.indexOf("ask")
        if (a >= 0 && a !== cur) { go(a, true) } else { typed = true; land(true) }
    }

    // ── using it ── (`byHand`: a click on the item, which on a slider mutes)
    function use(byHand) {
        const it = item
        if (missed) {
            if (it.key !== "ask") { shaker.kick(Ease.calm ? 0 : Ease.kick(9)); Sounds.play("wrong"); return }
            const words = field.text
            missed = false
            field.text = ""
            mode = "panel"
            Items.seen = it.key
            ask.take("")
            Asker.ask(words)
            return
        }
        settle.stop()
        Items.seen = it.key
        if (it.mode === "toggle") { mode = it.mode; flip(); return }
        if (it.mode === "slider") {
            if (byHand && it.mute) { mode = it.mode; Sounds.play("tap"); it.mute() }
            else if (byHand || mode === "text") mode = it.mode
            else close()
            return
        }
        if (it.mode === "panel") {
            const ready = mode === "panel"
            mode = "panel"
            if (it.view === "ask") { Asker.wake(); ask.take() }
            else if (it.view === "media") { if (ready) media.toggle() }
            else if (!lister.enter() && ready && it.on && !it.on()) flip()
            return
        }
        Sounds.play("tap")
        doing = it.doing || ""
        it.run()
        // (a wallpaper is looked at: the bar stays, until Enter on the one that's up)
        if (it.file && byHand) return
        close()
    }
    function flip() {
        const it = item
        if (!it.flip || !it.on) return
        Sounds.play(it.on() ? "off" : "on")
        it.flip()
    }
    function level(v) {
        const it = item
        if (!it.set) return
        if (Math.round(v * 20) !== Math.round(it.value() * 20)) Sounds.tick()
        it.set(v)
    }
    function nudge(d) {
        // (the field is still the last one's slider for a moment after the item changed)
        if (!item.set) return
        const v = Math.max(0, Math.min(1, Math.round((item.value() + d * 0.05) * 100) / 100))
        if (v === item.value()) { shaker.kick(Ease.calm ? 0 : d * Ease.kick(5)); return }
        level(v)
    }

    // ── open and close ──
    function show(at) {
        const f = Hyprland.focusedMonitor, s = f ? Quickshell.screens.find(s => s.name === f.name) : null
        if (!open && s && screen !== s) screen = s
        field.text = ""
        missed = false
        doing = ""
        const i = at < 0 || at === undefined ? 0 : at
        if (!open) {
            Sounds.play("open")
            cur = i
            stay = item.key
            reel.jump(i)
            types.jump(Items.types.indexOf(item.type))
            typed = false
            // (it arrives as what it is: a list asked for by its key is a list at once)
            mode = item.mode
            Items.seen = item.key
            Items.open = true
            open = true
            hinting = seen.opened < hints
            if (hinting) seen.opened++
        } else go(i)
        field.forceActiveFocus()
    }
    function close() {
        if (!open) return
        if (doing === "") Sounds.play("close")
        open = false
        Items.open = false
        Items.seen = ""
        Items.settle()
        settle.stop()
        leaveList()
        Asker.stop()
        // (one that was stopped halfway goes too; a question it asked waits)
        if (!Asker.confirm) Asker.clear()
    }
    function toggle() { open ? close() : show(0) }
    // a shared key (Super + C, D…): opens at `at`; pressed again there, it goes
    function toggleAt(at, there) { if (open && there) close(); else show(at) }

    IpcHandler {
        target: "spotlight"
        function toggle(): void { win.toggle() }
        function open(): void { if (!win.open) win.show(0) }
        function close(): void { win.close() }
        // straight to one of them, by its key (Items.qml): wifi, volume, power…
        function go(key: string): string { const i = Items.indexOf(key); if (i < 0) return "nothing called " + key; win.show(i); return "" }
        // what's showing, for tests and scripts: { open, key, name, type, mode, status, typed }
        function where(): string { return JSON.stringify({ open: win.open, key: win.item.key, name: win.faceOf(win.item).name, type: win.item.type, mode: win.mode, status: win.status, typed: field.text, row: win.lister.at, count: win.items.length, size: [Math.round(stage.width), Math.round(stage.middle), Math.round(stage.middleHigh), Math.round(stage.leftHigh)] }) }
    }
    IpcHandler { target: "center"; function toggle(): void { win.toggleAt(Items.indexOf("volume"), win.item.type === "Setting") } }
    IpcHandler { target: "apps"; function toggle(): void { win.toggleAt(0, win.item.type === "App") } }
    IpcHandler { target: "wallpaper"; function toggle(): void { win.toggleAt(win.startOf("Wallpaper"), win.item.type === "Wallpaper") } }
    IpcHandler { target: "power"; function toggle(): void { win.toggleAt(Items.indexOf("power"), win.item.key === "power"); if (win.open) stepIn.restart() } }
    IpcHandler {
        target: "assistant"
        function toggle(): void { if (Shared.assistant) { win.toggleAt(Items.indexOf("ask"), win.item.key === "ask"); if (win.open) { Asker.wake(); win.askNow("") } } }
        function open(): void { if (Shared.assistant && !(win.open && win.item.key === "ask")) toggle() }
        function close(): void { if (win.item.key === "ask") win.close() }
        function ask(text: string): void { open(); Asker.ask(text) }
        function start(text: string): void { open(); win.askNow(text) }
    }
    function askNow(text) { settle.stop(); mode = "panel"; Items.seen = "ask"; ask.take(text) }
    // (Power opened by its key: the arrows are for its rows at once)
    Timer { id: stepIn; interval: 200; onTriggered: if (win.open && win.panel) win.lister.enter() }

    // how often it was opened, for the line that says how it works
    property bool hinting: false
    FileView {
        path: Settings.state + "/seen.json"
        printErrors: false
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        JsonAdapter { id: seen; property int opened: 0 }
    }

    // the list that's showing: rows, or tiles
    readonly property var lister: board.it && board.it.tiles ? tiles : rows
    function leaveList() { rows.leave(); tiles.leave() }

    // ── the keys ──
    function handles(event) {
        const k = event.key, inList = lister.at >= 0, it = item
        if (k === Qt.Key_Escape) {
            if (inList) leaveList()
            else if (field.text !== "" && mode === "text") { field.text = ""; missed = false }
            else close()
        } else if (k === Qt.Key_Up || k === Qt.Key_Down) {
            const d = k === Qt.Key_Down ? 1 : -1
            if (inList) lister.step(d); else step(d)
        } else if (k === Qt.Key_Tab || k === Qt.Key_PageDown) stepType(1)
        else if (k === Qt.Key_Backtab || k === Qt.Key_PageUp) stepType(-1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (inList) lister.press(lister.rows[lister.at]); else use(false) }
        else if (inList && (k === Qt.Key_Left || k === Qt.Key_Right)) lister.side(k === Qt.Key_Right ? 1 : -1)
        else if (inList && k === Qt.Key_Delete) lister.more(lister.rows[lister.at])
        else if (mode === "slider" && (k === Qt.Key_Left || k === Qt.Key_Right)) nudge(k === Qt.Key_Right ? 1 : -1)
        else if (panel && it.view === "media" && (k === Qt.Key_Left || k === Qt.Key_Right)) media.skip(k === Qt.Key_Right ? 1 : -1)
        else if (panel && !it.view && k === Qt.Key_Right) lister.enter()
        else if (k === Qt.Key_Space && inList) lister.press(lister.rows[lister.at])
        else if (k === Qt.Key_Space && (mode === "toggle" || panel && it.on) && !fresh(800)) flip()
        else if (k === Qt.Key_Space && panel && it.view === "media" && !fresh()) media.toggle()
        else if (k === Qt.Key_Backspace && mode !== "text") { if (field.text === "") return true; search_ = true; return false }
        else {
            // a letter: it goes on with the word, or starts a new one. Then it's the field's own
            if (event.text.length > 0 && event.text >= " " && event.text !== "\x7f" && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) && mode !== "text" && !fresh()) field.text = ""
            return false
        }
        return true
    }
    property bool search_: false
    // still in the word: a letter was typed just now
    function fresh(within) { return field.text !== "" && Date.now() - typedAt < (within || sameWord) }

    // ═══════════════════════════════════ what you see ═══════════════════════════════════
    // the screen behind, a little darker, so the pieces stand out (not behind a wallpaper you're looking at)
    Rectangle {
        anchors.fill: parent
        color: Colors.scrim
        opacity: !win.open ? 0 : win.picture ? 0 : 0.28
        Behavior on opacity { NumberAnimation { duration: 260 } }
    }
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: win.close()
        onWheel: wheel => reelArea.turn(wheel)
    }

    SpringValue { id: shaker; stiffness: Motion.springs.shake.stiffness; dampingRatio: Motion.springs.shake.dampingRatio; epsilon: 0.05 }

    // ── what the pieces need ── measured on the words themselves, unseen
    SmoothText { id: nameSize; visible: false; color: "black"; text: win.faceOf(win.item).name; font.pixelSize: 12; font.weight: 800 }
    SmoothText { id: stateSize; visible: false; color: "black"; text: win.status; font.pixelSize: 12; font.weight: 700; font.features: ({ tnum: 1 }) }
    Caption { id: strip; visible: false; width: stage.sheet.width; text: nameSize.text }
    // the wallpapers close by, read before you get to them: each comes in its own shape at once
    readonly property size read: { const n = Math.round(1024 * (screen ? screen.devicePixelRatio : 1)); return Qt.size(n, n) }
    Repeater {
        model: win.open ? [-2, -1, 1, 2, 0] : []
        Image {
            required property int modelData
            // (from another kind of thing: the one the wallpapers begin with)
            readonly property var it: win.picture ? win.items[win.cur + modelData] || null : modelData === 0 ? win.items[win.startOf("Wallpaper")] || null : null
            visible: false
            source: it && it.file ? it.image : ""
            sourceSize: win.read
            mipmap: true
            asynchronous: true
            onStatusChanged: if (status === Image.Ready && it) Items.learn(it.file, implicitWidth / implicitHeight)
        }
    }

    Item {
        id: stage
        readonly property real most: win.width - 24
        height: 1

        // ── where it rests ── near its edge (Settings app → Spotlight → Edge), in the middle of it: 0 is the left or the
        // top, 1 the right or the bottom. The pieces hang from that line, so they grow away from the edge. A new edge or
        // place while it's open: it slides there
        readonly property string edge: Settings.edge
        readonly property bool upright: edge === "left" || edge === "right"
        readonly property real off: Math.round(win.height * Settings.place)
        // what's left for a piece to grow into
        readonly property real room: win.height - (upright ? 24 : off) - 24
        property real across: edge === "left" ? 0 : edge === "right" ? 1 : 0.5
        property real down: edge === "top" ? 0 : edge === "bottom" ? 1 : 0.5
        property real gapX: upright ? off : 0
        property real gapY: upright ? 0 : off
        Behavior on across { enabled: win.open && !Ease.calm; Move { ease: Ease.resize } }
        Behavior on down { enabled: win.open && !Ease.calm; Move { ease: Ease.resize } }
        Behavior on gapX { enabled: win.open && !Ease.calm; Move { ease: Ease.resize } }
        Behavior on gapY { enabled: win.open && !Ease.calm; Move { ease: Ease.resize } }
        readonly property real restX: { const g = Math.max(12, Math.min(gapX, win.width - width - 12)); return g + (win.width - 2 * g - width) * across }
        x: restX + shaker.value
        y: Math.round(gapY + (win.height - 2 * gapY) * down)
        // (at rest on whole pixels: the words are sharp)
        function hang(h) { const y = -h * down; return Math.abs(h - Math.round(h)) < 0.01 ? Math.round(y) : y }

        // ── how big each piece is ── from what it holds
        // a wallpaper's: its own ratio, and as much of the screen as any other, unless there's no room for it
        readonly property size sheet: {
            const r = Items.ratios[win.item.file || ""] || win.width / Math.max(1, win.height)
            const area = Math.max(130000, Math.min(460000, win.width * win.height * win.pictureShare))
            const wide = Math.min(Math.sqrt(area * r), most - win.pictureSearch - rightWants - 2 * win.gap)
            const w = Math.min(wide, Math.min(win.height * 0.64, room - 60) * r)
            return Qt.size(Math.round(w), Math.round(w / r))
        }
        readonly property real fieldWants: win.mode === "text" ? Math.max(win.picture ? win.pictureSearch : 0, 62 + field.contentWidth + (rest.visible ? rest.implicitWidth : 0) + 28)
            : win.panel ? Math.max(win.listWide, win.item.view === "media" ? media.wide + 24 : 0) : win.listWide
        readonly property real middleWants: win.picture ? sheet.width : Math.max(win.panel ? win.sideSmall : win.side, Math.min(win.namesTo, Math.ceil(nameSize.implicitWidth) + 28))
        readonly property real rightWants: Math.max(win.panel ? win.sideSmall : win.side, Math.min(win.statesTo, stateWide + 28))
        readonly property real stateWide: Math.ceil(stateSize.implicitWidth) + (win.mark ? 19 : 0)
        readonly property real stateMore: Math.min(2, Math.max(0, Math.ceil(stateWide / (win.statesTo - 28)) - 1)) * 15
        // the row's own height: a name or a state on two lines makes it higher
        readonly property real high: win.picture ? win.high : Math.max(win.high, Math.ceil(Math.min(nameSize.implicitWidth / (win.namesTo - 28), 3)) * 16 + 78, win.high + stateMore)

        width: Math.min(most, Math.max(win.widest, fieldWants + middleWants + rightWants + 2 * win.gap))
        property real middle: middleWants
        property real rightWide: rightWants
        property real leftHigh: win.panel ? Math.min(win.panelFits, room) : high
        property real middleHigh: win.picture ? sheet.height + strip.implicitHeight : high
        Behavior on width { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on middle { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on rightWide { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on leftHigh { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on middleHigh { enabled: win.open; Move { ease: Ease.resize } }
        // from past its edge, and back over it, all of it: turned, a piece is higher than it stands
        readonly property real clear: win.height * 0.15 + Math.max(leftHigh, middleHigh, high)
        readonly property real away: edge === "top" ? -off - clear : edge === "bottom" ? off + clear : 0
        readonly property real aside: edge === "left" ? -restX - width - clear : edge === "right" ? win.width - restX + clear : 0

        // ═════════════ the search field, and what it turns into ═════════════
        Piece {
            id: fieldPiece
            // (from the left, the right one leads: they don't run through each other)
            slot: stage.edge === "left" ? 2 : 0
            here: win.open
            away: stage.away
            aside: stage.aside
            y: stage.hang(height)
            width: Math.max(96, stage.width - stage.middle - stage.rightWide - 2 * win.gap)
            height: stage.leftHigh
            // (a slider and a switch are two parts with a gap between: nothing behind them)
            color: win.mode === "slider" || win.mode === "toggle" ? "transparent" : Colors.surface_container_high
            radii: win.panel ? [win.big, stage.edge === "top" ? win.tight : win.big, stage.edge === "bottom" ? win.tight : win.big, win.big] : [win.round, win.tight, win.tight, win.round]

            // the light that means the AI, round the piece while it thinks
            AiGlow { id: glow; anchors.fill: parent; z: -1; radius: win.big; thinking: Asker.busy && win.open && win.panel && win.item.key === "ask"; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }

            MouseArea { anchors.fill: parent; cursorShape: win.mode === "text" ? Qt.IBeamCursor : Qt.ArrowCursor; onClicked: field.forceActiveFocus(); onWheel: wheel => reelArea.turn(wheel) }

            // ── the field ──
            Mode {
                shown: win.mode === "text"
                stays: true
                SymbolIcon { x: 24; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 26; weight: 500; color: win.missed ? Colors.error : Colors.on_surface_variant; Behavior on color { ColorAnimation { duration: Ease.fade } } }
                TextInput {
                    id: field
                    anchors { left: parent.left; leftMargin: 62; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                    font.family: Shared.textFont
                    font.pixelSize: 19
                    font.weight: 500
                    renderType: Text.QtRendering
                    color: Colors.on_surface
                    selectionColor: Colors.primary
                    selectedTextColor: Colors.on_primary
                    clip: true
                    focus: true
                    maximumLength: 200
                    Accessible.name: "Search"
                    Keys.onPressed: event => {
                        win.search_ = false
                        event.accepted = win.handles(event)
                        // Backspace in a slider, a switch or a list: back to the word, one letter less
                        if (win.search_ && !event.accepted) win.mode = "text"
                    }
                    onTextEdited: win.search()
                    SmoothText { visible: field.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Search"; font: field.font; color: Colors.on_surface_variant }
                    // the rest of its name, after what you typed
                    SmoothText {
                        id: rest
                        visible: field.text !== "" && !win.missed && field.cursorPosition === field.text.length
                        x: field.contentWidth
                        anchors.verticalCenter: parent.verticalCenter
                        text: Search.rest(win.faceOf(win.item).name, field.text)
                        font: field.font
                        color: Colors.on_surface_variant
                        opacity: 0.6
                    }
                }
            }
            // ── a slider ──
            Mode {
                shown: win.mode === "slider"
                Level {
                    id: slider
                    anchors.fill: parent
                    outer: win.round
                    inner: win.tight
                    // (kept while it fades out, once the item is another)
                    property var it: null
                    readonly property var now: win.item.mode === "slider" ? win.item : null
                    onNowChanged: if (now) it = now
                    value: it ? it.value() : 0
                    muted: !!it && !!it.muted && it.muted()
                    icon: it ? win.faceOf(it).icon : ""
                    held: slide.pressed
                }
                MouseArea {
                    id: slide
                    anchors.fill: parent
                    anchors.margins: -slider.over
                    enabled: win.mode === "slider" && win.item.mode === "slider"
                    preventStealing: true
                    cursorShape: Qt.SizeHorCursor
                    onPressed: mouse => win.level(slider.at(mouse.x - slider.over))
                    onPositionChanged: mouse => win.level(slider.at(mouse.x - slider.over))
                    property real sum: 0
                    onWheel: wheel => { sum += wheel.angleDelta.y; while (Math.abs(sum) >= 120) { win.nudge(sum > 0 ? 1 : -1); sum -= Math.sign(sum) * 120 } }
                }
            }
            // ── a switch ──
            Mode {
                id: switcher
                shown: win.mode === "toggle"
                property var it: null
                readonly property var now: win.item.mode === "toggle" ? win.item : null
                onNowChanged: if (now) it = now
                Choice { anchors.fill: parent; outer: win.round; inner: win.tight; on: !!switcher.it && switcher.it.on(); sides: switcher.it && switcher.it.sides || [["close", "Off"], ["check", "On"]]; onFlipped: win.flip() }
                // (the wheel goes on to the next item)
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: wheel => reelArea.turn(wheel) }
            }
            // ── a list ──
            Mode {
                id: board
                shown: win.panel
                property var it: null
                readonly property var now: win.item.mode === "panel" ? win.item : null
                onNowChanged: if (now) it = now
                // (its rows are only worked out while it shows)
                readonly property bool live: shown || opacity > 0
                MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus(); onWheel: wheel => reelArea.turn(wheel) }
                SymbolIcon { x: 22; y: 23; text: board.it ? win.faceOf(board.it).icon : ""; size: 26; filled: true; color: Colors.primary }
                SmoothText { x: 58; y: 12; height: 48; width: parent.width - 140; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; text: board.it ? board.it.name : ""; font.pixelSize: 22; font.weight: 800; color: Colors.on_surface }
                Knob {
                    anchors.right: parent.right; anchors.rightMargin: 16
                    y: 20
                    visible: !!board.it && !!board.it.on
                    on: visible && board.it.on()
                    held: power.pressed
                    MouseArea { id: power; anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: win.flip() }
                }
                Item {
                    x: 12; y: 60
                    width: parent.width - 24
                    height: parent.height - y - 12
                    Rows {
                        id: rows
                        anchors.fill: parent
                        visible: !!board.it && !board.it.view && !board.it.tiles
                        rows: board.live && board.it && board.it.rows && !board.it.view && !board.it.tiles ? board.it.rows() : []
                        none: board.live && board.it && board.it.none ? board.it.none() : ({ icon: "", text: "" })
                        onDone: goes => { if (goes) win.close() }
                        onKeysBack: if (win.open) field.forceActiveFocus()
                    }
                    Tiles {
                        id: tiles
                        anchors.fill: parent
                        visible: !!board.it && !!board.it.tiles
                        columns: board.it && board.it.tiles || 1
                        rows: board.live && board.it && board.it.tiles ? board.it.rows() : []
                        none: board.live && board.it && board.it.none ? board.it.none() : ({ icon: "", text: "" })
                        onDone: goes => { if (goes) win.close() }
                    }
                    MediaPanel { id: media; anchors.fill: parent; visible: !!board.it && board.it.view === "media" }
                    AskPanel { id: ask; bar: win; anchors.fill: parent; visible: !!board.it && board.it.view === "ask" }
                }
            }
        }

        // ═════════════ the item ═════════════
        Piece {
            id: itemPiece
            slot: 1
            here: win.open
            away: stage.away
            aside: stage.aside
            x: fieldPiece.width + win.gap
            y: stage.hang(height)
            width: stage.middle
            height: stage.middleHigh
            color: Colors.primary_container
            radii: { const r = reelArea.pressed && !reelArea.dragging ? win.pressed : win.picture ? win.big : win.tight; return [r, r, r, r] }
            ClippingRectangle {
                anchors.fill: parent
                color: "transparent"
                radius: itemPiece.tile.topLeftRadius
                Reel {
                    id: reel
                    anchors.fill: parent
                    count: win.items.length
                    cell: Component { ItemCell { item: win.items[parent ? parent.at : 0] || null; face: win.faceOf(item); turning: win.open; read: win.read } }
                }
            }
            // (a hair of light round a picture: it may be the very one it lies on)
            Rectangle { anchors.fill: parent; visible: win.picture; radius: itemPiece.tile.topLeftRadius; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.28) }
            RollArea {
                id: reelArea
                reel: reel
                onTurned: d => win.step(d)
                onLanded: i => { if (i === win.cur) reel.rollTo(i); else win.go(i) }
                onTapped: { field.forceActiveFocus(); win.use(true) }
            }
        }

        // ═════════════ the type ═════════════
        Piece {
            id: typePiece
            slot: stage.edge === "left" ? 0 : 2
            here: win.open
            away: stage.away
            aside: stage.aside
            x: itemPiece.x + itemPiece.width + win.gap
            y: stage.hang(height)
            width: stage.rightWide
            height: stage.high
            readonly property string type: win.item.type
            readonly property color ink: Colors.ink(type === "Setting" ? Colors.on_secondary_container : type === "Control" ? Colors.on_tertiary : type === "Wallpaper" ? Colors.on_primary : Colors.on_tertiary_container, color)
            color: type === "Setting" ? Colors.secondary_container : type === "Control" ? Colors.tertiary : type === "Wallpaper" ? Colors.primary : Colors.tertiary_container
            radii: typeArea.pressed && !typeArea.dragging ? [win.pressed, win.pressed, win.pressed, win.pressed] : [win.tight, win.round, win.round, win.tight]
            Cookie { anchors.centerIn: parent; width: Math.min(parent.width, parent.height) - 14; height: width; kind: typePiece.type; color: typePiece.ink; opacity: 0.14; turning: win.open; lap: 22000 }
            Reel {
                id: types
                anchors.fill: parent
                count: Items.types.length
                cell: Component {
                    Item {
                        id: cell
                        readonly property int at: parent ? parent.at : 0
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: (parent.height - 72 - stage.stateMore) / 2
                            spacing: 1
                            SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: win.typeIcons[cell.at] || ""; size: 30; filled: true; color: typePiece.ink }
                            SmoothText { anchors.horizontalCenter: parent.horizontalCenter; text: Items.types[cell.at] || ""; font.pixelSize: 14; font.weight: 800; color: typePiece.ink }
                        }
                    }
                }
                // it follows the items, unless it's the one being turned
                Connections {
                    target: win
                    function onItemChanged() { if (!types.held) { const k = Items.types.indexOf(win.item.type); if (k !== types.index) types.rollTo(k) } }
                }
            }
            // how it stands: a small symbol and a word
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: (parent.height - 72 - stage.stateMore) / 2 + 52
                spacing: 4
                SymbolIcon { visible: win.mark !== ""; y: (Math.min(stand.height, 18) - height) / 2; text: win.mark; size: 15; weight: 700; filled: true; color: typePiece.ink }
                SmoothText {
                    id: stand
                    width: Math.min(Math.ceil(implicitWidth), Math.max(1, typePiece.width - 24 - (win.mark ? 19 : 0)))
                    elide: Text.ElideRight
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    text: win.status
                    font.pixelSize: 12
                    font.weight: 700
                    font.features: ({ tnum: 1 })
                    color: typePiece.ink
                }
            }
            RollArea {
                id: typeArea
                reel: types
                onTurned: d => win.stepType(d)
                onLanded: i => { const t = Items.types[i]; if (t === win.item.type || Items.firstOf(t) < 0) types.rollTo(Items.types.indexOf(win.item.type)); else { types.rollTo(i); win.go(win.startOf(t)) } }
                // it says what a press does ("Open", "On"), so it does it
                onTapped: { field.forceActiveFocus(); win.use(true) }
            }
        }

        // how it works, the first few times
        Hints {
            anchors.horizontalCenter: parent.horizontalCenter
            // (on the side away from the bottom edge)
            readonly property real high: Math.max(stage.leftHigh, stage.middleHigh)
            y: stage.edge === "bottom" ? -high - 16 - height : high * (1 - stage.down) + 16
            opacity: win.open && win.hinting ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 260 } }
        }
    }
}
