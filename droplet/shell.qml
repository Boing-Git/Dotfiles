import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "dial-e/screenshot" as DialE
import "puffy/desktop" as Puffy
import "puffy/theme" as PuffyLook
import "puffy/windows" as PuffyWindows

// The circle shell: everything is a circle, and you get things done by dragging one onto
// the next.
//
// At rest there is nothing on screen, and nothing happens when the mouse only passes
// over the edge. Press on the edge (the right one, or the one Settings → Edge picks) and
// pull: a drop is drawn out of the edge, still joined to it by a neck of liquid. Pull far
// enough and it comes free: that is the seed, and the first circles bud out round where
// it came free (Control center, Apps, Media, Windows, Workspaces, Screenshot, …,
// Power). The drop
// is still in your hand: drag it onto one of them and the two join, the drop swings back
// to its place, and now you hold that circle, with the circles inside it budding out in
// turn. Go on, each circle onto the next, until you drag one onto a task (the tinted
// ones): it runs and lights up, and everything stays out, to do it again or do another.
// A task that takes you somewhere else (an app, a window, a workspace, the power menu, a
// screenshot) ends it: the chain lights up from the seed to the task and runs back in, e.g.
//
//     edge → seed → Apps → Firefox
//
// Or just click: a click on a circle on offer joins it as if the last one had been dragged
// onto it, a press on a slider's band sets the level there (drag along the band to change
// it), and a click on the edge pops the drop out. You don't have to hold the button the
// whole way: let go after a drag and the circle you held swings back to its place; a click
// on a circle of the chain (the seed too) picks it up, and it follows the mouse without the
// button until the next click puts it down. Picking up an earlier circle of the chain goes
// back to it, and so does dragging the circle you hold back onto any circle before it (the
// seed too: everything after it runs back in). Where a circle can
// be searched (Apps, a Wi-Fi password) just type. A click on the empty screen (or
// Backspace) goes back one; Esc, or pushing the seed back into the edge lets it all run
// back in.
//
// Or the keys: the arrows (and Tab) go from circle to circle, Enter takes the one they are
// on (the first, if none), Left and Right move a slider, Page Up / Down scroll a long list.
// The shells' own keys (Super + D, C, …: hypr/modules/dialBinds.lua) open it straight at
// their circle. More circles than fit: a slider along the fan scrolls them (so does the wheel).
//
// Everything moves like liquid: circles are drops (Bubble.qml) joined by necks and threads
// of the same stuff (Goo.qml). What the circles are and do is in Tree.qml.
//
//   qs -p <this folder>                              run it
//   qs -p <this folder> ipc call circles toggle      open / close from a keybind
//   CIRCLES_DEMO=1 qs -p <this folder>               try it: tasks only say what they'd do
Scope {
    id: root

    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "droplet"
        WlrLayershell.layer: WlrLayer.Overlay

        // the keys only while it's open (Esc, Backspace, Enter, and typing to search). They neither come nor
        // go in the middle of a press: Hyprland moving the focus ends it there, and with it the drag
        property bool keys: false
        // (a chain that took you somewhere has let go of them already, so the window it went to keeps them)
        function settleKeys() { if (!area.pressed) keys = web.phase === "open" && !web.finished }
        Connections { target: web; function onPhaseChanged() { win.settleKeys() } function onFinishedChanged() { win.settleKeys() } }
        Connections { target: area; function onPressedChanged() { win.settleKeys() } }
        WlrLayershell.keyboardFocus: keys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // at rest only a strip along the edge takes the mouse: not its ends (other shells live
        // in the corners), nor the AI's strip in the middle of the top edge (Assistant.qml);
        // while a drop is out, the whole screen does
        readonly property bool resting: web.phase === "rest"
        readonly property real aiStrip: side === "top" && ai.item ? ai.item.stripWidth : 0
        mask: Region {
            x: !win.resting ? 0 : win.across ? win.cornerClear : win.side === "left" ? 0 : win.width - win.strip
            y: !win.resting ? 0 : !win.across ? win.cornerClear : win.side === "top" ? 0 : win.height - win.strip
            width: !win.resting ? win.width : win.across ? win.width - win.cornerClear * 2 : win.strip
            height: !win.resting ? win.height : win.across ? win.strip : win.height - win.cornerClear * 2
            Region {
                intersection: Intersection.Subtract
                x: (win.width - win.aiStrip) / 2
                width: win.resting ? win.aiStrip : 0
                height: win.strip
            }
        }

        // ── the edge it comes out of ── (Settings → Edge) "left", "right", "top" or "bottom"
        readonly property string side: Settings.edge
        readonly property bool across: side === "top" || side === "bottom"
        // how far (x, y) is out from the edge, and where along the edge it is
        function depth(x, y) { return side === "right" ? width - x : side === "left" ? x : side === "top" ? y : height - y }
        function along(x, y) { return side === "top" || side === "bottom" ? x : y }
        // the point `d` px out from the edge at `a` along it (a negative `d`: behind it)
        function point(a, d) {
            return side === "right" ? Qt.point(width - d, a) : side === "left" ? Qt.point(d, a)
                : side === "top" ? Qt.point(a, d) : Qt.point(a, height - d)
        }
        // (x, y), kept from going past the edge
        function inside(x, y) { return depth(x, y) >= 0 ? Qt.point(x, y) : point(along(x, y), 0) }
        // moved to another edge while nothing is out: the hidden seed waits behind the new one
        // (once the bindings have caught up with the change)
        Connections {
            target: Settings
            function onEdgeChanged() { Qt.callLater(win.hideSeed) }
        }
        // (and once the window has its size, as the shell starts: until then the edge is at 0, 0)
        onWidthChanged: hideSeed()
        onHeightChanged: hideSeed()
        function hideSeed() {
            if (!web || !seed || web.phase !== "rest") return
            web.restAt = (across ? width : height) / 2
            const p = point(web.restAt, -(seed.r + 6))
            seed.jumpTo(p.x, p.y)
        }

        // ── settings ── sizes are px
        // a circle's radius, the seed's, how much bigger a `big` circle is, and a picture to
        // pick (a wallpaper)
        readonly property real bubbleR: 42
        readonly property real seedR: 28
        readonly property real bigger: 1.2
        readonly property real picture: 1.4
        // the search bar round the circles on offer: how far past the farthest circle's edge its
        // middle lies (clear of the names under them), its least and greatest length (M3's), and
        // the least room between it and the screen's edges
        readonly property real searchOut: 76
        readonly property real searchLength: 360
        readonly property real searchMost: 720
        readonly property real searchEdge: 8

        // the strip along the edge that can be pulled, and how much of the edge is left alone
        // at each end
        readonly property real strip: 10
        readonly property real cornerClear: 110

        // how far the drop must be pulled to come free (it pinches off right there), and the size
        // of the body of liquid behind the edge it is drawn from (it stays that size: pulling
        // never swells the edge)
        readonly property real pullOut: 80
        readonly property real edgeR: 58

        // how far the next circles come out from the one they belong to, the room each needs
        // along their arc (two radii plus this gap), and the widest that arc may fan (degrees)
        readonly property real step: 144
        readonly property real gap: 44
        readonly property real fanMax: 230

        // the fan would rather go further out than open wider than this (degrees): a fan
        // that wraps round the circle it came from is hard to read and to drag through
        readonly property real fanEasy: 130
        // the seed's own fan may open to a half circle: the edge is behind it, so it can't wrap
        // round, and its circles stay near the edge, a short drag away
        readonly property real fanEdge: 170
        // a fan that would sit further out than this (px) takes two rows: its first half on the
        // inner one, the rest a row further out, so a long list (the seed's circles, Apps) comes
        // in closer
        readonly property real twoRows: 500
        // (the seed's own circles stay one arc for longer: near a corner, where there is only a
        // quarter circle for them, two rows read as a jumble)
        readonly property real twoRowsSeed: 800

        // circles never come closer than this to the screen's edges
        readonly property real edge: 70

        // the cursor counts as on a circle this far past its rim, and a press that moves less
        // than `clickSlop` before it is let go is a click, not a drag
        readonly property real reach: 10
        readonly property real clickSlop: 8

        // the seed let go this near the edge it came out of goes back in
        readonly property real pushIn: 46

        // at most this many circles are out at once (a group's `page` can say fewer): more,
        // and a slider along the fan scrolls through the rest
        readonly property int most: 12

        // how many circles' room a slider takes on the fan (Slider.qml): a level, and the
        // seekbar (the media timeline, the Scroll of a long list): as long as a level's
        readonly property int sliderSlots: 4
        readonly property int seekSlots: 4

        // ms between one circle budding out and the next, between one circle of a finished
        // chain lighting up and the next, and between one running back in and the next
        readonly property int budStagger: 38
        readonly property int doneStagger: 90
        readonly property int closeStagger: 70

        // how dark the screen behind gets while it's open (0..1), and ms a finished chain
        // stays lit before it is let go
        readonly property real dim: 0.42
        readonly property int doneHold: 1000

        // ms the words at the top say what a task just did, and ms between looks at whether
        // what's on offer has changed (a network found, the track changed)
        readonly property int saidHold: 1400
        readonly property int lookEvery: 1500

        // Quickshell 0.3.2 on Qt 6.12 crashes while showing its own "reloaded" popup, so don't
        // show it (reloads still happen; the log still says so)
        Connections {
            target: Quickshell
            function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
            function onReloadFailed(error) { Quickshell.inhibitReloadPopup() }
        }

        IpcHandler {
            target: "circles"
            function toggle(): void { if (web.phase === "open") web.collapse(); else if (web.phase === "rest") web.popOut() }
            function open(): void { if (web.phase === "rest") web.popOut() }
            function close(): void { web.collapse() }
            // where everything that's out is on the screen, for Guide's video, which drags it (scripts/parts/film.py):
            // [{ name, x, y, r, held }], the seed first; and the level of the slider that's out, if one is, as
            // the points its band goes through from empty to full ("slider")
            function where(): string {
                if (web.phase !== "open") return "[]"
                const sl = web.slider, out = web.chain.concat(web.cands).map(b => ({
                    name: b === seed ? "seed" : String(b.node.key || b.node.label || ""), x: b.toX, y: b.toY, r: b.r, held: b === web.grabbed
                }))
                if (sl && !sl.seek) out.push({ name: "slider", at: sl.value, points: [0, 1, 2, 3, 4, 5, 6].map(i => {
                    const p = sl.pointAt((i / 6 - 0.5) * sl.length, 0)
                    return [p.x, p.y]
                }) })
                return JSON.stringify(out)
            }
        }
        // the shells' shared keys (hypr/modules/dialBinds.lua, through scripts/shell): each one
        // opens Droplet straight at its circle, and lets it go when pressed again there
        IpcHandler { target: "center"; function toggle(): void { web.toggleAt(["Control center"]) } }
        IpcHandler { target: "apps"; function toggle(): void { web.toggleAt(["Apps"]) } }
        IpcHandler { target: "wallpaper"; function toggle(): void { web.toggleAt(["Wallpapers"]) } }
        IpcHandler { target: "power"; function toggle(): void { web.toggleAt(["Power"]) } }
        // (the screenshot key's `screenshot open` is the screenshot tool's own: see the bottom)

        Item {
            id: web
            anchors.fill: parent
            focus: true
            // gone at once while the screenshot tool takes its picture of the screen
            opacity: shooter.phase === "freezing" ? 0 : 1

            // "rest"     nothing out: the edge waits
            // "pull"     a drop is being pulled out of the edge (the button is held)
            // "open"     the drop came free: it is the seed, and circles can be connected
            // "closing"  the chain is running back in
            property string phase: "rest"

            // ── the chain ── the circles connected so far (the seed first) and the circles the
            // last one can be connected to next. Each circle draws the liquid to the one it
            // came out of itself (Bubble.qml), so the chain's threads are part of its circles
            property var chain: [seed]
            property var cands: []
            readonly property var head: chain[chain.length - 1]

            // the curved slider on offer with the circles (a node with `slider`), or null
            property var slider: null

            // a chain that reached a task that takes you away: it stays lit for a moment, then
            // it's let go
            property bool finished: false

            // the circle in the hand (the last of the chain, while the button is held on it), or null
            property var grabbed: null
            property real cursorX: 0
            property real cursorY: 0

            // where the button went down, and whether it has moved off that spot since
            property point pressAt: Qt.point(0, 0)
            property bool moved: false
            // the press did something by itself (a click that joined a circle or set a level): its
            // release is not also a click on the empty screen
            property bool pressUsed: false
            // the press began on the slider's band: until it is let go, the band follows the hand
            property bool sliding: false
            // the mouse left the window with the button down: Hyprland can take the pointer away
            // mid-drag (as the window grows from the edge's strip to the whole screen), and the
            // release Qt makes up for it then isn't the user's. The drag carries on with the mouse,
            // button or not (`floating`), until the next click lets go
            property bool pressLeft: false
            property bool floating: false
            // when the drop came free (ms): a release right then is the compositor's, not the hand's
            property real freedAt: 0
            readonly property bool holding: phase === "pull" || grabbed !== null || sliding

            // true after a task ran, until the hand has left the circles on offer: holding
            // still on it doesn't do it over and over
            property bool spent: false

            // when a task that stays out last ran (ms)
            property real actedAt: 0

            // what was typed, for a circle that can be searched (cleared on every other circle)
            property string query: ""

            // what a task just did, for a moment
            property string said: ""
            Timer {
                id: hush
                interval: win.saidHold
                onTriggered: web.said = ""
            }
            function say(text) {
                said = text
                hush.restart()
            }

            // where the seed came free (its place while the shell is open), and where along the
            // edge it went back in (it waits behind the edge there until the edge is touched)
            property point anchor: Qt.point(0, 0)
            property real restAt: 0

            // ── holding a circle ── it follows the hand until it is let go, then swings back
            // to its place. (The seed's own bindings do this for it: see below)
            function grab(b) {
                if (grabbed === b) return
                drop()
                grabbed = b
                if (b && b !== seed) b.grabbed = true
                follow()
            }
            function drop() {
                const b = grabbed
                grabbed = null
                if (!b || b === seed || b.role === "gone") return
                b.grabbed = false
                b.toX = b.homeX
                b.toY = b.homeY
            }
            function follow() {
                const b = grabbed
                if (!b || b === seed) return
                b.toX = cursorX
                b.toY = cursorY
            }

            // ── where the next circles go ── fanned out from the last circle's place, away
            // from the one before it; the nearer the screen's edge, the more the fan turns
            // back in towards the middle of the screen
            function fan(n, usualR, oneRow) {
                const h = head, prev = chain.length > 1 ? chain[chain.length - 2] : null
                const hx = h.homeX, hy = h.homeY
                let ox = width / 2 - hx, oy = height / 2 - hy
                const od = Math.hypot(ox, oy) || 1
                ox /= od
                oy /= od
                let bx = ox, by = oy
                if (prev) {
                    const dx = hx - prev.homeX, dy = hy - prev.homeY, d = Math.hypot(dx, dy) || 1
                    const pull = Math.pow(Math.min(1, od / (0.42 * Math.min(width, height))), 2)
                    bx = dx / d * (1 - pull) + ox * pull
                    by = dy / d * (1 - pull) + oy * pull
                }
                const base = Math.atan2(by, bx)

                // each needs `need` px along the arc. Find the stretch of the arc round the last
                // circle that is on the screen (nearest the way we're heading), and if the
                // circles don't fit on it, go further out, where the arc is longer. A fan that
                // would end up further out than `twoRows` takes two rows instead (not with a
                // slider: its band takes the row's end): its first half on the inner row, the
                // rest a row further out, each between two inner ones, so there is a way through
                const need = (usualR || win.bubbleR) * 2 + win.gap, widest = win.fanMax * Math.PI / 180
                const easy = (prev ? win.fanEasy : win.fanEdge) * Math.PI / 180
                // on the screen, and clear of the chain so far: its circles and the threads
                // between them (a new fan never lands on the way it came)
                const clear = win.bubbleR * 2 + win.reach
                const off = (x, y, a, b) => {
                    const vx = b.homeX - a.homeX, vy = b.homeY - a.homeY, l = vx * vx + vy * vy || 1
                    const t = Math.max(0, Math.min(1, ((x - a.homeX) * vx + (y - a.homeY) * vy) / l))
                    return Math.hypot(x - a.homeX - t * vx, y - a.homeY - t * vy)
                }
                const ok = (a, d) => {
                    const x = hx + d * Math.cos(a), y = hy + d * Math.sin(a)
                    if (x < win.edge || x > width - win.edge || y < win.edge + 40 || y > height - win.edge - 56) return false
                    for (let i = 1; i < chain.length; i++)
                        if (off(x, y, chain[i - 1], chain[i]) < clear) return false
                    return true
                }
                const one = Math.PI / 90
                // in `rows` rows: how many on the inner one, how many steps wide the fan is, how
                // far out it is, the on-screen stretch there and the angle of one step
                const lay = rows => {
                    // px along the inner row from one circle to the next (two rows: room for an
                    // outer one between them, and a way through), and how much further out the
                    // outer row is (each outer circle `need` from the two inner ones beside it)
                    const inner = rows < 2 ? n : Math.ceil(n / 2)
                    const steps = rows < 2 ? n - 1 : inner - (n % 2 ? 1 : 0.5)
                    const each = rows < 2 ? need : need + win.gap
                    const lift = rows < 2 ? 0 : Math.sqrt(Math.max(0, need * need - each * each / 4))
                    const on = (a, d) => ok(a, d) && (rows < 2 || ok(a, d + lift))
                    // from the nearest out: the stretch that holds the fan within `limit` radians
                    const search = limit => {
                        let dist = win.step, pick = null
                        for (; dist <= win.step * 6; dist += 30) {
                            // the stretches of the arc round the last circle that are on the screen
                            // (and clear of the chain), from half way round one way to the other
                            const runs = []
                            let run = null
                            for (let k = -90; k <= 90; k++) {
                                const a = base + k * one
                                if (!on(a, dist)) { run = null; continue }
                                if (run) run.to = a
                                else runs.push(run = { from: a, to: a })
                            }
                            // the one nearest the way we're heading that holds it (the fan bends
                            // round to where there is room before it goes further out)
                            const span = each / dist * steps
                            const away = r => Math.max(0, r.from - base, base - r.to)
                            const fits = runs.filter(r => span <= Math.min(limit, r.to - r.from)).sort((p, q) => away(p) - away(q))
                            if (fits.length > 0) return { dist: dist, pick: fits[0], fit: true }
                            // (out of room even at the furthest: the longest stretch there, squeezed)
                            if (runs.length > 0) pick = runs.reduce((p, q) => q.to - q.from > p.to - p.from ? q : p)
                        }
                        return { dist: win.step * 6, pick: pick, fit: false }
                    }
                    // nowhere far enough out holds it (big pictures in the middle of the screen):
                    // it opens wider instead, as wide as `fanMax`
                    let f = search(easy)
                    if (!f.fit) f = search(widest)
                    const pick = f.pick
                    return { inner: inner, steps: steps, dist: f.dist, lift: lift, from: pick ? pick.from : base, to: pick ? pick.to : base, step: each / f.dist }
                }
                let l = lay(1)
                if (!oneRow && n > 2 && l.dist > (prev ? win.twoRows : win.twoRowsSeed)) {
                    const two = lay(2)
                    if (two.dist + two.lift < l.dist) l = two
                }
                const room = Math.min(widest, l.to - l.from)
                const spacing = l.steps > 0 && l.step * l.steps > room ? room / l.steps : l.step

                // centred on the way we're heading, slid along to stay on the on-screen stretch.
                // The first circle where you'd start reading: the top of a fan that runs up and
                // down, the left of one that runs across (then the outer row, the same way)
                const span = spacing * l.steps
                const start = Math.max(l.from, Math.min(l.to - span, base - span / 2))
                const ex = Math.cos(start + span) - Math.cos(start), ey = Math.sin(start + span) - Math.sin(start)
                const flip = n > 1 && (Math.abs(ey) > Math.abs(ex) ? ey < 0 : ex < 0)
                const out = []
                for (let i = 0; i < n; i++) {
                    const outer = i >= l.inner
                    const t = (outer ? i - l.inner + 0.5 : i) * spacing
                    const a = flip ? start + span - t : start + t
                    const d = l.dist + (outer ? l.lift : 0)
                    // (with its angle round the last circle: a fan can open past a half circle,
                    // where the angle between two points no longer says which way round it goes)
                    out.push({ x: hx + d * Math.cos(a), y: hy + d * Math.sin(a), a: a })
                }
                return out
            }

            // a circle's radius: a picture to pick (a wallpaper) is bigger, a `big` one a little
            function radiusOf(k) { return win.bubbleR * (k.square ? win.picture : k.big ? win.bigger : 1) }

            // what the last circle offers right now: its own circles, or (once something is
            // typed) what it finds for that. More than a page of them: a page at a time, from
            // `scrollAt`, and a slider along the fan that scrolls through the rest (the wheel and
            // the keys move it too); the circles flow along the fan as it moves (look → flow)
            // (`fit`: fewer than that, where the fan has no room for more without overlapping)
            property int fit: 0
            readonly property int page: Math.min(head.node.page || win.most, fit || win.most)
            property int scrollAt: 0
            property int scrollTotal: 0
            property string want: ""    // the circle toggleAt looks for, while it blooms
            function kids() {
                const n = head.node
                const all = query === "" ? n.children() : n.search ? n.search(query) : named(n.children(), query)
                const list = all.filter(k => !k.slider), own = all.filter(k => k.slider)
                scrollTotal = list.length
                const room = list.length - page
                if (room <= 0) return all
                // a circle asked for by name (the power key's "Power") opens at its own page
                const w = want === "" ? -1 : list.findIndex(k => k.label === want)
                if (w >= 0) scrollAt = w
                scrollAt = Math.max(0, Math.min(room, scrollAt))
                const at = scrollAt
                // (scrolling changes nothing outside the shell: it is no task, and runs in the demo too)
                return list.slice(at, at + page).concat(own.length ? own : [{
                    label: "Scroll", icon: "swap_horiz", leaf: true, slider: true, scroll: true, step: 1 / room, value: at / room,
                    set: v => scrollTo(Math.round(v * room)),
                    shown: v => { const i = Math.round(v * room); return (i + 1) + "–" + (i + page) + " of " + list.length }
                }])
            }
            // the circles called `q`: those whose name starts with it first, then those that
            // contain it (a slider stays); none: a circle that says so
            function named(all, q) {
                q = q.toLowerCase()
                const name = k => String(k.label || "").toLowerCase()
                const found = all.filter(k => !k.slider && name(k).startsWith(q))
                    .concat(all.filter(k => !k.slider && !name(k).startsWith(q) && name(k).includes(q)))
                if (found.length === 0) return [Tree.task("Nothing called that", "search_off", "Nothing to open", () => {})]
                return found.concat(all.filter(k => k.slider))
            }
            function scrollTo(i) {
                const next = Math.max(0, Math.min(scrollTotal - page, i))
                if (scrollTotal <= page || next === scrollAt) return
                Sounds.tick()
                scrollAt = next
                look(true)
            }

            // the slider on offer moved a step (a key, the wheel): `d` +1 is up, or further along
            function nudge(d) {
                const s = slider
                if (!s || phase !== "open" || finished) return
                const v = Math.max(0, Math.min(1, s.value + d * (s.node.step || 0.05)))
                if (v === s.value) return
                s.value = v
                s.commit()
                settled()
            }
            // a level was set: say so (a scroll says nothing), and let the circles show it soon
            function settled() {
                if (slider && !slider.node.scroll) say(Tree.last)
                lookSoon.start()
            }

            // The circles on offer moved along by `k` (what was at i + k is at i now): those
            // that go out of view run back into the last circle, the rest slide to their new
            // places along the fan, and the new ones bud out into the free ones
            function flow(k, list) {
                const n = cands.length
                const slots = cands.map(c => Qt.point(c.homeX, c.homeY))
                const goneOut = k > 0 ? cands.slice(0, k) : cands.slice(n + k)
                const stay = k > 0 ? cands.slice(k) : cands.slice(0, n + k)
                for (const c of goneOut) c.leaveInto(head.cx, head.cy)
                const at = i => k > 0 ? i : i - k              // a staying circle's new index
                stay.forEach((c, i) => {
                    const p = slots[at(i)]
                    c.homeX = p.x; c.homeY = p.y; c.toX = p.x; c.toY = p.y
                    c.node = list[at(i)]
                })
                const fresh = []
                const from = k > 0 ? n - k : 0, to = k > 0 ? n : -k
                for (let i = from; i < to; i++)
                    fresh.push(bubbleC.createObject(bubbles, {
                        node: list[i], from: head, r: radiusOf(list[i]),
                        toX: slots[i].x, toY: slots[i].y, homeX: slots[i].x, homeY: slots[i].y,
                        delay: (i - from) * win.budStagger
                    }))
                cands = k > 0 ? stay.concat(fresh) : fresh.concat(stay)
                pointAtFocus()
            }

            // what a circle shows: two with the same face are the same thing
            function faceOf(c) { return (c.art || c.image || "") + "|" + c.label }

            // how far `now` is `old` moved along (now[i] is old[i + k] wherever both have one),
            // 0 when it isn't a move
            function shiftOf(old, now) {
                const a = old.map(faceOf), b = now.map(faceOf), n = a.length
                if (b.every((x, i) => x === a[i])) return 0
                for (let k = 1; k < n; k++)
                    for (const s of [k, -k])
                        if (b.every((x, i) => i + s < 0 || i + s >= n || x === a[i + s]) && a.some((x, i) => i - s >= 0 && i - s < n)) return s
                return 0
            }

            // the last circle's own circles bud out of it, one after another (it shivers as
            // they leave it). A slider among them takes the end of the fan: a band along it
            function bloom() {
                scrollAt = 0
                fit = 0
                clearCands()
                // as many as fit here side by side (the rest scroll), each with the room the usual
                // one of them needs: a `big` one among them only narrows the gap beside it (room for
                // the biggest all along would push half of the seed's circles off a 1080p screen).
                // A slider's room is counted in plain circles, however big the ones beside it
                let all, sl, list, at
                for (;;) {
                    all = kids()
                    sl = all.find(k => k.slider) || null
                    list = all.filter(k => !k.slider)
                    const usual = list.map(radiusOf).sort((a, b) => a - b)[list.length >> 1] || win.bubbleR
                    at = fan(list.length + (sl ? Math.ceil((sl.scroll ? win.seekSlots : win.sliderSlots) * win.bubbleR / usual) : 0), usual, !!sl)
                    // (squeezed so tight that two side by side would overlap: fewer)
                    const tight = list.some((k, i) => i > 0 && Math.hypot(at[i].x - at[i - 1].x, at[i].y - at[i - 1].y) < radiusOf(k) + radiusOf(list[i - 1]) + 4)
                    if (!tight || list.length <= 2) break
                    fit = list.length - 1
                }
                head.jiggle(0.16)
                cands = list.map((k, i) => bubbleC.createObject(bubbles, {
                    node: k, from: head, r: radiusOf(k),
                    toX: at[i].x, toY: at[i].y, homeX: at[i].x, homeY: at[i].y, delay: i * win.budStagger
                }))
                if (sl) {
                    const a = at[list.length], b = at[at.length - 1], hx = head.homeX, hy = head.homeY
                    slider = sliderC.createObject(bubbles, {
                        node: sl, cx: hx, cy: hy, radius: Math.hypot(a.x - hx, a.y - hy), a0: a.a, sweep: b.a - a.a,
                        reach: win.reach
                    })
                }
                placeSearch(list, at)
                // the keys start on the first of them
                focusAt = keyed && cands.length > 0 ? 0 : -1
                pointAtFocus()
            }

            // the search bar: an arc round the last circle just past the fan's farthest circle
            // and its name, centred on the fan and as long as it is (from `searchLength` to
            // `searchMost` px), on the stretch of that arc that is on the screen and clear of the
            // words at the top: the one nearest the fan's middle
            function placeSearch(list, at) {
                if (at.length === 0) return
                const hx = head.homeX, hy = head.homeY
                let far = 0
                for (let i = 0; i < list.length; i++) far = Math.max(far, Math.hypot(at[i].x - hx, at[i].y - hy) + radiusOf(list[i]))
                const R = far + win.searchOut
                const from = Math.min(...at.map(p => p.a)), to = Math.max(...at.map(p => p.a)), mid = (from + to) / 2
                const least = win.searchLength / R, wanted = Math.min(win.searchMost / R, Math.max(least, to - from))
                const m = searchBar.band / 2 + win.searchEdge
                const on = a => {
                    const x = hx + R * Math.cos(a), y = hy + R * Math.sin(a)
                    return x >= m && x <= width - m && y >= m && y <= height - m
                        && (y > where.lowest + m || Math.abs(x - width / 2) > where.width / 2 + m)
                }
                const one = Math.PI / 180, runs = []
                let run = null
                for (let k = -180; k <= 180; k++) {
                    const a = mid + k * one
                    if (!on(a)) { run = null; continue }
                    if (run) run.to = a
                    else runs.push(run = { from: a, to: a })
                }
                const away = r => Math.max(0, r.from - mid, mid - r.to)
                const best = runs.filter(r => r.to - r.from >= least).sort((p, q) => away(p) - away(q))[0]
                    || runs.sort((p, q) => (q.to - q.from) - (p.to - p.from))[0] || { from: mid - least / 2, to: mid + least / 2 }
                const long = Math.min(wanted, best.to - best.from)
                searchBar.cx = hx
                searchBar.cy = hy
                searchBar.radius = R
                searchBar.a0 = Math.max(best.from, Math.min(best.to - long, mid - long / 2))
                searchBar.sweep = long
            }

            // what's on offer may have changed (a task switched something, a network was
            // found, a letter was typed, the list scrolled). As many circles as before: each
            // just takes its new face where it is, or they flow along. A different number: they
            // bud out afresh, if that's allowed right now (see calm())
            function look(afresh) {
                if (phase !== "open" || finished) return
                const own = Date.now() - actedAt < 1000     // (what you just did shows at once)
                freshen()
                const all = kids(), sl = all.find(k => k.slider) || null, list = all.filter(k => !k.slider)
                if (list.length !== cands.length || !sl !== !slider) { if (afresh) bloom(); return }
                const k = list.length > 1 ? shiftOf(cands.map(c => c.node), list) : 0
                if (k !== 0) flow(k, list)
                else for (let i = 0; i < list.length; i++) {
                    // (a new face, e.g. a whole page on: it wobbles as it takes it)
                    if (faceOf(cands[i].node) !== faceOf(list[i])) { cands[i].jiggle(0.12); if (!own) cands[i].turnedAt = Date.now() }
                    cands[i].node = list[i]
                }
                if (slider) { slider.node = sl; if (!slider.hot && Date.now() - slider.touched > 1500) slider.value = sl.value }
            }
            // the chain's own circles that can say how they are now (what's playing, the volume) do.
            // (one whose thing is gone, a network out of range, stays as it was)
            function freshen() {
                for (const b of chain) {
                    const was = b.node
                    if (!was.live) continue
                    try { b.node = was.live() } catch (e) { continue }
                    // (while its slider moves, the slider says the level: what it set takes a moment to come back)
                    if (b === head && moving() && b.node.note) b.node.note = slider.words
                    // the network took its password: what was typed is no longer hidden as one, so
                    // it goes (it would show as words to find a circle by)
                    if (was.secret && !b.node.secret) query = ""
                }
            }
            // the level slider on offer is in the hand, or just was
            function moving() { return !!slider && !slider.node.scroll && (slider.hot || Date.now() - slider.touched < 1500) }
            Connections {
                target: web.slider
                function onValueChanged() {
                    const h = web.head
                    if (web.slider.node.scroll || !web.slider.hot || !h.node.note) return
                    h.node = Object.assign({}, h.node, { note: web.slider.words })
                }
            }
            // a level changed (its slider, the keys, another app): the circle it belongs to and the
            // slider say so at once, not at the next look
            function levelled() { if (slider && !slider.node.scroll) look(false); else freshen() }
            Connections {
                target: Tree
                enabled: web.phase === "open" && !web.finished
                function onLevelChanged() { web.levelled() }
                function onMutedChanged() { web.levelled() }
                function onBrightChanged() { web.levelled() }
                // (a network or a device came or went: at once, not at the next look)
                function onLinksChanged() { lookSoon.start() }
            }
            Timer {
                interval: win.lookEvery
                repeat: true
                running: web.phase === "open" && !web.finished
                onTriggered: web.look(web.calm())
            }
            Timer {
                id: lookSoon
                interval: 260
                onTriggered: web.look(web.calm())
            }

            // true when the circles on offer can be swapped for others: the button is up, or
            // the hand is not on its way to one of them (none is near it)
            function calm() {
                // (with the button up: not while the mouse rests on one, unless you just did something)
                if (!area.pressed) return !cands.some(c => c.hot) || Date.now() - actedAt < 3000
                return !cands.some(c => Math.hypot(c.homeX - cursorX, c.homeY - cursorY) < win.step * 0.6)
            }

            // the circles on offer are drawn back into the one they came out of
            function clearCands() {
                for (const c of cands) c.leaveInto(head.cx, head.cy)
                cands = []
                if (slider) slider.leave()
                slider = null
            }

            // ── the keys ── which of what's on offer they are on: a circle (its index in
            // `cands`) or the slider (just past them); -1 none. `keyed`: a key was used since
            // the mouse last moved, so a ring shows where they are
            property int focusAt: -1
            property bool keyed: false
            readonly property var focused: focusAt < 0 ? null : focusAt < cands.length ? cands[focusAt]
                : focusAt === cands.length ? slider : null
            // (the mouse's last place, to tell it moving from a window appearing under it)
            property point mouseAt: Qt.point(-1, -1)

            // along what's on offer (`d` +1: on). Past the last circle of a long list, the list
            // scrolls on by one instead (past the first, back); past the very last, the slider
            function moveFocus(d) {
                const n = cands.length + (slider ? 1 : 0)
                if (n === 0) return
                Sounds.tick()
                if (focusAt < 0) focusAt = d > 0 ? 0 : Math.max(0, cands.length - 1)
                else if (d > 0 && focusAt === cands.length - 1 && scrollAt + page < scrollTotal) scrollTo(scrollAt + 1)
                else if (d < 0 && focusAt === 0 && scrollAt > 0) scrollTo(scrollAt - 1)
                else focusAt = Math.max(0, Math.min(n - 1, focusAt + d))
                pointAtFocus()
            }
            // the circle the keys are on swells as one the mouse is on does
            function pointAtFocus() {
                if (!keyed) return
                for (const c of cands) c.hot = c === focused
            }

            // opened by a key at one of its circles (`path`: labels down from the seed's
            // circles); pressed again while that circle is the last one, it lets go
            function toggleAt(path) {
                const there = chain.length === path.length + 1 && path.every((l, i) => chain[i + 1].node.label === l)
                if (phase === "open" && !finished && there) { collapse(); return }
                if (phase === "rest") popOut()
                else if (phase === "open" && !finished) { Sounds.play("open"); backTo(0) }
                else return
                keyed = true
                for (const l of path) {
                    let c = cands.find(c => c.node.label === l)
                    // past the page on show: bloom again at the page it's on
                    if (!c && scrollTotal > page) { want = l; bloom(); want = ""; c = cands.find(c => c.node.label === l) }
                    if (!c) break
                    connect(c)
                }
            }

            // ── a screenshot ── (its circle, or the screenshot key): Dial-E's screenshot tool. As it
            // takes its picture everything here vanishes (see `opacity` above) and runs back in
            Connections {
                target: Tree
                function onShoot() { shooter.start(NaN, NaN) }
                function onAbout() { about.open() }
                function onOverview() { overview.toggle() }
            }
            Connections {
                target: shooter
                function onPhaseChanged() { if (shooter.phase === "freezing") web.collapse() }
            }

            // the drop came free of the edge at (x, y): it is the seed now, and it opens
            function openAt(x, y) {
                Sounds.play("open")
                anchor = Qt.point(Math.max(win.edge, Math.min(width - win.edge, x)), Math.max(win.edge, Math.min(height - win.edge, y)))
                finished = false
                spent = false
                query = ""
                said = ""
                phase = "open"
                Tree.open = true
                forceActiveFocus()
                seed.pulse()
                seed.jiggle(0.26)
                bloom()
            }

            // opened from a keybind: the seed comes out of the middle of the edge by itself
            function popOut() {
                const p = win.point((win.across ? width : height) / 2, win.pullOut + 40)
                cursorX = p.x
                cursorY = p.y
                openAt(p.x, p.y)
            }

            // the circle in the hand was dragged onto `b`, one of the circles on offer (or it
            // was clicked, or taken with Enter). A task runs and lights up, and everything stays
            // as it is, to do it again or do another; one that takes you somewhere else (`away`)
            // joins the chain instead, which lights up and is let go. A group joins the chain:
            // the one that was held swings back to its place, and `b` is the one in the hand now
            // (its own circles bud out)
            function connect(b) {
                // (it became something else just as you reached for it, Connect → Disconnect: not what you meant)
                if (b.node.leaf && Date.now() - b.turnedAt < 700) { b.jiggle(0.2); spent = true; return }
                if (b.node.leaf && !b.node.away) {
                    actedAt = Date.now()
                    b.node.run(b)
                    Sounds.play("tap")
                    b.flash()
                    b.hot = false
                    say(Tree.last)
                    spent = true
                    if (b.node.back) backOne()
                    else { lookSoon.restart(); pointAtFocus() }
                    return
                }
                const held = grabbed !== null
                drop()
                cands = cands.filter(c => c !== b)
                clearCands()
                b.role = "chain"
                b.hot = false
                b.pulse()
                chain = chain.concat([b])
                freshen()
                query = ""
                if (b.node.leaf) { finish(); Sounds.play("drop"); return }
                Sounds.play("open")
                bloom()
                if (held) grab(b)
            }

            // back to the circle at `i` of the chain: everything after it runs back into it
            // (the keys go back onto the circle they came from)
            function backTo(i) {
                if (i >= chain.length - 1) return
                Sounds.play("close")
                const from = chain[i + 1].node.label
                drop()
                clearCands()
                for (let k = chain.length - 1; k > i; k--) chain[k].leaveInto(chain[i].cx, chain[i].cy)
                chain = chain.slice(0, i + 1)
                query = ""
                bloom()
                if (keyed && cands.length > 0) {
                    focusAt = Math.max(0, cands.findIndex(c => c.node.label === from))
                    pointAtFocus()
                }
            }

            // back one, or (from the seed) all the way in
            function backOne() {
                if (chain.length > 1) backTo(chain.length - 2)
                else collapse()
            }

            // everything runs back: the chain into the seed, one circle after another from its
            // far end, then the seed into the edge
            function collapse() {
                if (phase !== "open") return
                if (!finished) Sounds.play("close")   // (a finished chain is let go by itself)
                closer.stop()
                lighter.stop()
                floating = false
                drop()
                clearCands()
                focusAt = -1
                phase = "closing"
                Tree.open = false
                retract.restart()
            }
            Timer {
                id: retract
                interval: win.closeStagger
                repeat: true
                triggeredOnStart: true
                onTriggered: {
                    if (web.chain.length > 1) {
                        const b = web.chain[web.chain.length - 1], into = web.chain[web.chain.length - 2]
                        b.leaveInto(into.cx, into.cy)
                        into.jiggle(0.14)
                        web.chain = web.chain.slice(0, -1)
                        return
                    }
                    stop()
                    web.finished = false
                    web.query = ""
                    web.said = ""
                    web.restAt = win.along(web.anchor.x, web.anchor.y)
                    web.phase = "rest"
                }
            }

            // the chain ends on a task that takes you away: it runs, and the chain lights up
            // from the seed to the task, one circle after another; then it is let go
            function finish() {
                if (finished || chain.length < 2 || !head.node.leaf) return
                finished = true
                head.node.run(head)
                // (it let everything go itself: a screenshot)
                if (phase !== "open") return
                lighter.next = 1
                lighter.restart()
            }
            Timer {
                id: lighter
                property int next: 1
                interval: win.doneStagger
                repeat: true
                triggeredOnStart: true
                onTriggered: {
                    if (next < web.chain.length) {
                        web.chain[next].role = "done"
                        web.chain[next].pulse()
                        next++
                        return
                    }
                    stop()
                    closer.restart()
                }
            }
            Timer {
                id: closer
                interval: win.doneHold
                onTriggered: web.collapse()
            }

            // the circle of `list` under (x, y), or null
            function under(list, x, y) {
                for (const b of list) if (Math.hypot(x - b.cx, y - b.cy) <= b.r + win.reach) return b
                return null
            }

            // (only circles that have reached their place: one still on its way out past the
            // hand is not one you dragged onto)
            function candidateAt(x, y) { return under(cands.filter(c => c.arrived), x, y) }

            // which circle of the chain before the last one (x, y) is on the place of, nearest
            // the hand's first; -1 none: the one in the hand was dragged back onto it. (Its
            // place, not where it is: just after a join it is still under the hand, on its way
            // back there)
            function earlierAt(x, y) {
                for (let i = chain.length - 2; i >= 0; i--) {
                    const p = chain[i]
                    if (Math.hypot(x - p.homeX, y - p.homeY) <= p.r + win.reach) return i
                }
                return -1
            }

            // Esc lets it all go (or first clears what was typed); Backspace rubs out a letter,
            // or goes back one; Enter takes the circle the keys are on (or the first); the
            // arrows and Tab go along what's on offer, Left and Right move the slider they're
            // on, Page Up / Down scroll a page; anything else is typed into a circle that can
            // be searched
            Keys.onPressed: event => {
                if (phase !== "open" || finished) return
                event.accepted = true
                keyed = true
                const k = event.key, onSlider = !!slider && focused === slider
                if (k === Qt.Key_Escape) {
                    if (query !== "") { query = ""; look(true) }
                    else collapse()
                } else if (k === Qt.Key_Backspace) {
                    if (query !== "") { query = query.slice(0, -1); look(true) }
                    else backOne()
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                    const c = focused && !onSlider ? focused : cands[0]
                    if (c && c.started) connect(c)
                } else if (onSlider && (k === Qt.Key_Left || k === Qt.Key_Right)) {
                    nudge(k === Qt.Key_Right ? 1 : -1)
                } else if (k === Qt.Key_Down || k === Qt.Key_Right || k === Qt.Key_Tab) {
                    moveFocus(1)
                } else if (k === Qt.Key_Up || k === Qt.Key_Left || k === Qt.Key_Backtab) {
                    moveFocus(-1)
                } else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp) {
                    scrollTo(scrollAt + (k === Qt.Key_PageDown ? page : -page))
                } else if (event.text.length === 1 && event.text >= " " && event.text !== "\x7f") {
                    query += event.text
                    look(true)
                } else {
                    event.accepted = false
                }
            }

            // the screen behind dims while it's open, so the circles stand out (it starts to
            // as the drop is pulled out)
            Rectangle {
                id: dimmer
                anchors.fill: parent
                color: Colors.scrim
                opacity: web.phase === "open" ? win.dim : web.phase === "pull" ? win.dim * Math.min(1, seed.out / win.pullOut) * 0.6 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            }

            // the glass everything below is made of, in the Liquid Glass design (Glass.qml)
            Glass {
                id: pane
                anchors.fill: parent
                awake: web.phase !== "rest" || seed.out > 0
                dim: dimmer.opacity
            }
            GlassBox { of: where; glass: pane; kind: where.telling ? "quiet2" : "neutral" }

            // (its place here when it isn't glass: a shape that comes back from the glass is put last, over everything)
            Item { id: neck; anchors.fill: parent }

            // ── the liquid ── under the circles
            // the seed's neck to the edge: it stretches as the drop is pulled out, and pinches
            // off about where the drop comes free. The body of liquid it is drawn from sits
            // behind the edge, level with the drop, and stays there whatever the pull (it is
            // filled too, so the neck runs into the edge with no gap)
            Goo {
                parent: pane.on ? pane.shapes : neck
                z: pane.on ? -1 : 0
                anchors.fill: parent
                visible: seed.out > 1 && !seed.lost
                readonly property point body: win.point(win.along(seed.cx, seed.cy), -win.edgeR)
                ax: body.x
                ay: body.y
                ar: win.edgeR
                bodyA: true
                bx: seed.cx
                by: seed.cy
                br: seed.reach(ax, ay) * seed.size
                color: seed.paint
                spread: 0.7
                // the neck lets go as the drop comes free, not after, and while it's still thick
                snapAt: (win.pullOut + win.edgeR + 4) / (win.edgeR + win.seedR)
                endWidth: 6
            }

            // ── the circles ──
            // the search bar, bent round the outside of the circles on offer (laid out at every
            // bloom; under every circle), only where it's needed: a list longer than the fan
            // holds, a circle that searches further than it shows or asks for words, or once
            // something is typed (typing anywhere fills it, so a short list still finds by name)
            SearchArc {
                id: searchBar
                glass: pane
                readonly property bool needed: web.query !== "" || !!web.head.node.ask || !!web.head.node.secret
                    || !!web.head.node.search || web.scrollTotal > web.page
                shown: needed && web.phase === "open" && !web.finished && web.cands.length > 0
                query: web.query
                hint: web.head.node.ask ? web.head.node.ask.charAt(0).toUpperCase() + web.head.node.ask.slice(1)
                    : "Search " + (web.chain.length < 2 ? "everything here" : web.head.node.label)
                secret: !!web.head.node.secret
            }

            // the necks and threads between them first, so every one lies under every circle
            Item { id: links; anchors.fill: parent }
            Item { id: bubbles; anchors.fill: parent; readonly property Item linkLayer: links; readonly property Item nameLayer: names; readonly property Item glass: pane }
            Item { id: names; anchors.fill: parent; z: 1 }
            Component { id: bubbleC; Bubble { id: one; ringed: web.keyed && web.focused === one } }
            Component { id: sliderC; Slider {} }

            // the seed: the drop pulled out of the edge, and the first circle of every chain.
            // At rest it waits behind the edge, out of sight; pulled, it follows the hand; free,
            // its place is where it came free, and it follows the hand again while it is held
            Bubble {
                id: seed
                glass: pane
                node: ({ label: "", icon: "hub", leaf: false, children: () => Tree.roots() })
                r: win.seedR
                fixedSize: true
                role: web.phase === "open" || web.phase === "closing" ? "chain" : "seed"
                grabbed: web.phase === "pull" || web.grabbed === seed

                // how far out of the edge its middle is; where it waits behind the edge, and
                // where the hand pulls it to (never past the edge)
                readonly property real out: win.depth(cx, cy) + r
                // not beside the edge at all while nothing is out: the window is only just getting its size
                readonly property bool lost: web.phase === "rest" && out > win.pullOut * 3
                readonly property point hidden: win.point(web.restAt, -(r + 6))
                readonly property point pulled: win.inside(web.cursorX, web.cursorY)
                homeX: web.anchor.x
                homeY: web.anchor.y
                toX: web.phase === "pull" ? pulled.x
                    : web.phase === "rest" ? hidden.x
                    : web.grabbed === seed ? web.cursorX
                    : web.anchor.x
                toY: web.phase === "pull" ? pulled.y
                    : web.phase === "rest" ? hidden.y
                    : web.grabbed === seed ? web.cursorY
                    : web.anchor.y
            }

            // where the keys are, once a key was used (the mouse puts it away): a ring round
            // that circle, or round the slider's knob
            Rectangle {
                readonly property var f: web.keyed ? web.focused : null
                readonly property bool knob: !!f && f === web.slider
                readonly property real d: !f ? 0 : knob ? f.knobD + 12 : (f.r * f.size + f.ringRoom) * 2
                visible: !!f && (knob || f.role !== "gone")
                x: (!f ? 0 : knob ? f.knobX : f.cx) - d / 2
                y: (!f ? 0 : knob ? f.knobY : f.cy) - d / 2
                width: d
                height: d
                radius: !f || knob || !f.node.square ? d / 2 : f.corner * f.size + 6
                color: "transparent"
                border.width: 3
                border.color: Colors.primary
            }

            // where you are, in words: the chain so far, what is being typed, what a task
            // just did. It drops in from the top
            Rectangle {
                id: where
                readonly property bool shown: web.phase === "open"
                readonly property bool telling: web.finished || web.said !== ""
                readonly property real restY: 36
                readonly property real lowest: restY + height
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property bool out: shown || path.opacity > 0.02
                y: out ? restY : 8
                width: path.implicitWidth + 32
                height: path.implicitHeight + 16
                radius: height / 2
                color: pane.on ? "transparent" : telling ? Colors.tertiary_container : Colors.surface_container
                opacity: out ? 1 : 0
                visible: opacity > 0
                // (its width follows a new text on a spring: until it is there the text stays inside)
                clip: path.implicitWidth + 16 > width
                Behavior on y { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.1 } }
                Behavior on width { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.1 } }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                SmoothText {
                    id: path
                    anchors.centerIn: parent
                    opacity: where.shown && where.opacity > 0.98 ? 1 : 0
                    ContentFade on opacity {}
                    text: {
                        if (web.finished) return Tree.last
                        if (web.said !== "") return web.said
                        if (web.chain.length < 2) return "Click a circle, drag the drop onto it, or use the arrows and Enter"
                        const n = web.head.node
                        return web.chain.slice(1).map(b => b.node.label).join("   →   ")
                    }
                    font.pixelSize: 14
                    font.weight: 600
                    color: parent.telling ? Colors.on_tertiary_container : Colors.on_surface
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: web.sliding ? Qt.ClosedHandCursor
                    : web.phase === "open" && web.slider && !isNaN(web.slider.valueAt(web.cursorX, web.cursorY)) ? Qt.PointingHandCursor : Qt.ArrowCursor

                // the mouse left with the button down (see pressLeft); or the press was taken away
                // (a slider's band isn't carried: it's let go with the button, wherever the mouse is)
                onExited: if (pressed && !web.sliding) web.pressLeft = true
                onCanceled: { if (web.sliding) letGo(0, 0, Qt.LeftButton); else if (web.holding) web.floating = true; console.info("droplet: press cancelled", web.phase) }

                onPressed: mouse => {
                    // a circle carried without the button (picked up with a click, or a drag
                    // Hyprland took the pointer from): this click puts it down, and its release
                    // is nothing more (not a click on the empty screen, not a click on the seed)
                    web.pressLeft = false
                    if (web.floating) {
                        web.floating = false
                        // (on the slider's band it's put down and the slider taken hold of, in one)
                        if (web.phase === "open" && !web.finished && mouse.button === Qt.LeftButton && web.slider && web.slider.press(mouse.x, mouse.y)) {
                            web.drop(); web.pressUsed = true; web.sliding = true; return
                        }
                        if (web.holding) { web.moved = true; web.pressUsed = true; letGo(mouse.x, mouse.y, Qt.LeftButton); return }
                    }
                    web.keyed = false
                    web.cursorX = mouse.x
                    web.cursorY = mouse.y
                    web.pressAt = Qt.point(mouse.x, mouse.y)
                    web.moved = false
                    web.pressUsed = false
                    if (web.finished || web.phase === "closing") return

                    // at rest only the edge can be pressed (the mask): a drop starts to come out,
                    // from behind the edge where it was pressed
                    if (web.phase === "rest") {
                        if (mouse.button !== Qt.LeftButton) return
                        web.restAt = win.along(mouse.x, mouse.y)
                        const p = win.point(web.restAt, -(seed.r + 6))
                        seed.jumpTo(p.x, p.y)
                        web.phase = "pull"
                        return
                    }

                    // the right button: back one
                    if (mouse.button === Qt.RightButton) { web.backOne(); return }

                    // on a circle of the chain: it is picked up. An earlier one than the last
                    // goes back to it first
                    const b = web.under(web.chain.slice().reverse(), mouse.x, mouse.y)
                    if (b) {
                        web.backTo(web.chain.indexOf(b))
                        web.grab(b)
                        return
                    }

                    // a click on a circle on offer joins it (as a drag onto it would)
                    const c = web.candidateAt(mouse.x, mouse.y)
                    if (c) { web.pressUsed = true; web.connect(c); return }

                    // a press on the slider's band: the level is set there, and follows the hand
                    // along the band until it is let go
                    if (web.slider && web.slider.press(mouse.x, mouse.y)) { web.pressUsed = true; web.sliding = true }
                }

                // the wheel moves the slider on offer, a notch a step: a level (up: more), or a
                // long list (down: further along)
                property real wheelSum: 0
                onWheel: wheel => {
                    wheelSum += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                    while (Math.abs(wheelSum) >= 120) {
                        const down = wheelSum < 0
                        wheelSum += down ? 120 : -120
                        if (web.slider) web.nudge(web.slider.node.scroll ? (down ? 1 : -1) : (down ? -1 : 1))
                    }
                }

                onPositionChanged: mouse => {
                    // the mouse moved (not a window appearing under it): the keys' ring goes
                    if (web.mouseAt.x >= 0 && Math.hypot(mouse.x - web.mouseAt.x, mouse.y - web.mouseAt.y) > 3) web.keyed = false
                    web.mouseAt = Qt.point(mouse.x, mouse.y)
                    web.cursorX = mouse.x
                    web.cursorY = mouse.y
                    if (pressed && Math.hypot(mouse.x - web.pressAt.x, mouse.y - web.pressAt.y) > win.clickSlop) web.moved = true

                    // pulled far enough: the drop comes free, still in the hand
                    if (web.phase === "pull") {
                        if ((pressed || web.floating) && win.depth(mouse.x, mouse.y) >= win.pullOut) {
                            web.openAt(mouse.x, mouse.y)
                            web.grab(seed)
                            web.freedAt = Date.now()
                        }
                        return
                    }
                    if (web.phase !== "open" || web.finished) return

                    // a press that began on the band: the level follows the hand along it
                    if (web.sliding) {
                        if (web.slider) web.slider.drag(mouse.x, mouse.y)
                        return
                    }
                    web.follow()

                    // the held circle on the slider's band: where it sits is the level (carried without
                    // the button it only passes over)
                    const s = web.slider
                    const v = s && web.grabbed && pressed ? s.valueAt(mouse.x, mouse.y) : NaN
                    if (s) s.hot = !isNaN(v)
                    if (!isNaN(v)) { s.slide(v); for (const k of web.cands) k.hot = false; return }

                    const c = web.candidateAt(mouse.x, mouse.y)
                    if (!web.keyed) for (const k of web.cands) k.hot = k === c
                    if (!c) web.spent = false
                    if (!web.grabbed) return

                    // the held circle was dragged onto one on offer: joined; back onto the
                    // place of any circle before it (the seed too): everything after that one
                    // is undone, and it is in the hand again
                    if (c) { if (!web.spent) web.connect(c); return }
                    const i = web.earlierAt(mouse.x, mouse.y)
                    if (i >= 0) {
                        web.backTo(i)
                        web.grab(web.chain[i])
                    }
                }

                onReleased: mouse => {
                    // (says what a release in the middle of a drag was: the way to see what Hyprland does)
                    if (web.holding) console.info("droplet: release while holding", web.phase, "left " + web.pressLeft, "ms since free " + (Date.now() - web.freedAt))
                    // made up by Qt after the mouse left mid-drag, or as the drop came free: the
                    // drag carries on
                    if (web.pressLeft || (web.grabbed === seed && Date.now() - web.freedAt < 400)) {
                        web.pressLeft = false
                        if (web.holding) { web.floating = true; return }
                    }
                    letGo(mouse.x, mouse.y, mouse.button)
                }
                function letGo(x, y, button) {
                    // let go before it came free: it runs back into the edge
                    // (a click, not a pull: it pops out on its own)
                    if (web.phase === "pull") { web.restAt = win.along(web.cursorX, web.cursorY); web.phase = "rest"; if (!web.moved) web.popOut(); return }

                    // let go of the band: the level stays where it was put
                    if (web.sliding) {
                        web.sliding = false
                        if (web.slider) { web.slider.commit(); web.settled() }
                        return
                    }
                    if (web.phase !== "open" || web.finished || button !== Qt.LeftButton) return
                    const b = web.grabbed

                    // a click on a circle of the chain (no drag): it stays in the hand, following
                    // the mouse without the button, until the next click puts it down
                    if (b && !web.moved && !(web.slider && web.slider.hot)) { web.floating = true; return }

                    // let go on the slider: the level stays where it was put
                    if (b && web.slider && web.slider.hot) { web.slider.commit(); web.settled() }
                    web.drop()

                    // the seed, clicked or pushed back into the edge: it all runs back in
                    if (b === seed && (!web.moved || win.depth(x, y) <= win.pushIn)) { web.collapse(); return }

                    // a click on the empty screen: back one
                    if (!b && !web.moved && !web.pressUsed && !web.under(web.cands, x, y)) web.backOne()
                }
            }
        }
    }

    // the screenshot tool: Dial-E's (droplet/dial-e links to its folder), its toolbar Droplet's
    // own drops (ShotDrops.qml)
    DialE.ScreenshotTool { id: shooter; dropBar: Component { ShotDrops {} } }

    // the shells' mascots (shared/About.qml): the About circle, qs ipc call about open
    About {
        id: about
        here: "droplet"
        roles: Colors
        glass: Component { Item {
            readonly property bool on: pane.on
            Glass { id: pane; anchors.fill: parent }
            GlassBox { of: about.card; glass: pane }
        } }
    }

    // the administrator's password, when an app needs it (shared/PolkitDialog.qml)
    PolkitDialog {
        id: password
        roles: Colors
        glass: Component { Item {
            readonly property bool on: passwordPane.on
            Glass { id: passwordPane; anchors.fill: parent }
            GlassBox { of: password.card; glass: passwordPane }
        } }
    }

    // every workspace at once (shared/overview, drawn with Puffy's parts): Super + Tab, Workspaces → See all
    PuffyWindows.OverviewPopup { id: overview }

    // the lock screen (hypridle, the Lock circle): Droplet's own
    Lock { id: lock }

    // the volume and brightness OSDs (none while the circles are out: they have their own sliders)
    Osd { busy: web.phase !== "rest" }
    // a notification arriving: a drop with a card, out of the edge (Control center → Notifications lists them)
    NotifyDrop {}

    // the desktop widgets every shell shows (shared/desktop/DesktopWidgets.qml, through the link to Puffy's folder)
    Puffy.DesktopWidgets { id: desktopWidgets }
    Binding { target: Tree; property: "albumWall"; value: desktopWidgets.albumWall }
    Binding { target: Tree; property: "looks"; value: PuffyLook.Looks }

    // A monitor that is turned off disconnects (DisplayPort does as it sleeps): Qt moves the
    // windows onto a placeholder and they don't come back by themselves. So once the screens
    // have settled after a change, rebuild (as Dial-E does); while locked, wait for the unlock
    property bool screensMoved: false
    Connections {
        target: Quickshell
        function onScreensChanged() { root.screensMoved = true; screensSettle.restart() }
    }
    Timer { id: screensSettle; interval: 1000; onTriggered: root.rebuildForScreens() }
    function rebuildForScreens() {
        if (!screensMoved || Quickshell.screens.length === 0 || lock.locked) return
        screensMoved = false
        Quickshell.reload(false)
    }
    Connections {
        target: lock
        // (later: the lock has to be let go first, or it's destroyed still holding)
        function onLockedChanged() { if (!lock.locked) Qt.callLater(root.rebuildForScreens) }
    }

    // A new theme (color-schemes/set-theme.sh asks): everything takes the colours where it stands
    IpcHandler { target: "theme"; function reload(): void { PuffyLook.Theme.reload(); Colors.reload() } }

    // the AI, pulled down out of the top edge (Settings: Ask the AI)
    LazyLoader {
        id: ai
        active: Settings.assistant
        Assistant {}
    }

    // the Infinite layout's zoom out: the whole canvas at once (shared/CanvasOverview.qml)
    CanvasOverview { roles: Colors; calm: Shared.reduceMotion; sounds: Sounds }
}
