import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "motion.js" as Motion
import "search.js" as Search

// The bar: three connected pieces, 2 px apart. The left one is the search field, and turns into the control of
// what's picked: a slider, a switch, a list. The middle one rolls through the items, the right one through the
// types. Type and the items roll to the best match; scroll, drag or use the arrows to go one at a time.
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
    // (a list is as high as its rows, between these; one that goes on shows a bit of the row that comes next)
    readonly property real panelLow: 216
    readonly property real panelHigh: 360      // five rows
    readonly property real panelFits: item.view ? 340 : Math.max(panelLow, rows.rows.length > 5 ? panelHigh + 26 : 72 + rows.rows.length * 58 - 2)
    readonly property real pictureWide: 132     // a wallpaper's picture
    readonly property real pictureHigh: 240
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

    function faceOf(i) { return i ? Object.assign({ name: i.name, short: i.short || i.name, icon: i.icon, image: i.image || "" }, i.look ? i.look() : {}) : { name: "", short: "", icon: "", image: "" } }
    function stateOf(i) { return i.state ? i.state() : i.on ? (i.on() ? "On" : "Off") : "" }
    // the third piece's second line
    readonly property string status: doing !== "" ? doing : missed ? (item.key === "ask" ? "Enter asks" : "No match") : stateOf(item)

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
        rows.leave()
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
        rows.leave()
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
            else if (!rows.enter() && ready && it.on && !it.on()) flip()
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
        if (!it.flip) return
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
        rows.leave()
        Asker.stop()
        if (Asker.answer !== "") Asker.clear()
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
        function where(): string { return JSON.stringify({ open: win.open, key: win.item.key, name: win.faceOf(win.item).name, type: win.item.type, mode: win.mode, status: win.status, typed: field.text, row: rows.at, count: win.items.length }) }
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
    Timer { id: stepIn; interval: 200; onTriggered: if (win.open && win.panel) rows.enter() }

    // how often it was opened, for the line that says how it works
    property bool hinting: false
    FileView {
        path: Settings.state + "/seen.json"
        printErrors: false
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        JsonAdapter { id: seen; property int opened: 0 }
    }

    // ── the keys ──
    function handles(event) {
        const k = event.key, inList = rows.at >= 0, it = item
        if (k === Qt.Key_Escape) {
            if (inList) rows.leave()
            else if (field.text !== "" && mode === "text") { field.text = ""; missed = false }
            else close()
        } else if (k === Qt.Key_Up || k === Qt.Key_Down) {
            const d = k === Qt.Key_Down ? 1 : -1
            if (inList) rows.step(d); else step(d)
        } else if (k === Qt.Key_Tab || k === Qt.Key_PageDown) stepType(1)
        else if (k === Qt.Key_Backtab || k === Qt.Key_PageUp) stepType(-1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (inList) rows.press(rows.rows[rows.at]); else use(false) }
        else if (inList && k === Qt.Key_Left) rows.leave()
        else if (inList && k === Qt.Key_Delete) rows.more(rows.rows[rows.at])
        else if (inList && k === Qt.Key_Right) return true
        else if (mode === "slider" && (k === Qt.Key_Left || k === Qt.Key_Right)) nudge(k === Qt.Key_Right ? 1 : -1)
        else if (panel && it.view === "media" && (k === Qt.Key_Left || k === Qt.Key_Right)) media.skip(k === Qt.Key_Right ? 1 : -1)
        else if (panel && !it.view && k === Qt.Key_Right) rows.enter()
        else if (k === Qt.Key_Space && inList) rows.press(rows.rows[rows.at])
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

    Item {
        id: stage
        width: Math.min(win.widest, win.width - 24)
        height: 1
        x: (win.width - width) / 2 + shaker.value
        y: Math.round(win.height * Settings.place)

        // ── how big each piece is ──
        property real middle: win.picture ? win.pictureWide : win.panel ? win.sideSmall : win.side
        property real rightWide: win.panel ? win.sideSmall : win.side
        property real leftHigh: win.panel ? Math.min(win.panelFits, win.height - y - 24) : win.high
        property real middleHigh: win.picture ? Math.min(win.pictureHigh, win.height - y - 24) : win.high
        Behavior on middle { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on rightWide { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on leftHigh { enabled: win.open; Move { ease: Ease.resize } }
        Behavior on middleHigh { enabled: win.open; Move { ease: Ease.resize } }
        readonly property real away: win.height * 1.15 - y

        // ═════════════ the search field, and what it turns into ═════════════
        Piece {
            id: fieldPiece
            slot: 0
            here: win.open
            away: stage.away
            width: stage.width - stage.middle - stage.rightWide - 2 * win.gap
            height: stage.leftHigh
            // (a slider is two parts with a gap round its handle: nothing behind them)
            color: win.mode === "slider" ? "transparent" : win.mode === "toggle" && win.item.on && win.item.on() ? Colors.primary_container : Colors.surface_container_high
            radii: win.panel ? [win.big, win.tight, win.big, win.big]
                 : win.mode === "toggle" && win.item.on && win.item.on() ? [win.round, win.round, win.round, win.round]
                 : [win.round, win.tight, win.tight, win.round]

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
                readonly property bool on: !!it && it.on()
                SmoothText { x: 32; anchors.verticalCenter: parent.verticalCenter; text: switcher.on ? "On" : "Off"; font.pixelSize: 24; font.weight: 800; color: switcher.on ? Colors.on_primary_container : Colors.on_surface; Behavior on color { ColorAnimation { duration: Ease.fade } } }
                Knob { anchors.right: parent.right; anchors.rightMargin: 28; anchors.verticalCenter: parent.verticalCenter; on: switcher.on; held: tap.pressed }
                MouseArea { id: tap; anchors.fill: parent; enabled: switcher.shown; cursorShape: Qt.PointingHandCursor; onClicked: win.flip(); onWheel: wheel => reelArea.turn(wheel) }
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
                SmoothText { x: 20; y: 12; height: 48; width: parent.width - 100; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; text: board.it ? board.it.name : ""; font.pixelSize: 22; font.weight: 800; color: Colors.on_surface }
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
                        visible: !!board.it && !board.it.view
                        rows: board.live && board.it && board.it.rows && !board.it.view ? board.it.rows() : []
                        none: board.live && board.it && board.it.none ? board.it.none() : ({ icon: "", text: "" })
                        onDone: goes => { if (goes) win.close() }
                        onKeysBack: if (win.open) field.forceActiveFocus()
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
            x: fieldPiece.width + win.gap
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
                    cell: Component { ItemCell { item: win.items[parent ? parent.at : 0] || null; face: win.faceOf(item); turning: win.open; tall: itemPiece.height / win.pictureHigh } }
                }
            }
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
            slot: 2
            here: win.open
            away: stage.away
            x: itemPiece.x + itemPiece.width + win.gap
            width: stage.rightWide
            height: win.high
            readonly property string type: win.item.type
            readonly property color ink: Colors.ink(type === "Setting" ? Colors.on_secondary_container : type === "Control" ? Colors.on_tertiary : type === "Wallpaper" ? Colors.on_primary : Colors.on_tertiary_container, color)
            color: type === "Setting" ? Colors.secondary_container : type === "Control" ? Colors.tertiary : type === "Wallpaper" ? Colors.primary : Colors.tertiary_container
            radii: typeArea.pressed && !typeArea.dragging ? [win.pressed, win.pressed, win.pressed, win.pressed] : [win.tight, win.round, win.round, win.tight]
            Cookie { anchors.fill: parent; anchors.margins: 8; kind: typePiece.type; color: typePiece.ink; opacity: 0.14; turning: win.open; lap: 22000 }
            Reel {
                id: types
                anchors.fill: parent
                count: Items.types.length
                cell: Component {
                    Item {
                        id: cell
                        readonly property int at: parent ? parent.at : 0
                        SmoothText { anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -9; text: Items.types[cell.at] || ""; font.pixelSize: 16; font.weight: 800; font.letterSpacing: -0.2; color: typePiece.ink }
                    }
                }
                // it follows the items, unless it's the one being turned
                Connections {
                    target: win
                    function onItemChanged() { if (!types.held) { const k = Items.types.indexOf(win.item.type); if (k !== types.index) types.rollTo(k) } }
                }
            }
            SmoothText {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: 16 }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: win.status
                font.pixelSize: 12
                font.weight: 600
                font.features: ({ tnum: 1 })
                opacity: 0.9
                color: typePiece.ink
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
        SmoothText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(stage.leftHigh, stage.middleHigh) + 20
            opacity: win.open && win.hinting ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 260 } }
            text: "Type to find anything.  ↑ ↓ or scroll for items, Tab for types, Enter to use one."
            font.pixelSize: 13
            font.weight: 600
            color: "white"
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.55)
        }
    }
}
