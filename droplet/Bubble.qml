import QtQuick
import QtQuick.Shapes
import "motion.js" as Motion
import "music.js" as MusicPath
import "m3shapes.js" as M3

// One circle of the circle shell: an icon in a disc with its name under it.
//
// It behaves like a drop of liquid. It buds out of the circle it belongs to (`from`): it
// starts inside that one, travels to its place on a loose spring, stretched along the way
// it moves, and the liquid between the two (Goo) thins and pinches off as it gets there.
// Landing, being touched, being connected: each makes it wobble like jelly and settle. In
// its place it drifts a little, as if afloat. Connected, the liquid to its parent stays as
// a thread: the chain. Told to leave, it is drawn back into where it came from.
//
// The last circle of the chain is the one you hold: `grabbed`, it follows the hand, and
// the liquid between it and the circles round it reaches out as it nears them.
Item {
    id: root

    // what it stands for: { label, icon, leaf, note, on, image, art, ... } (see Tree.qml)
    property var node: ({})

    // the circle it came out of (null: the seed, which comes out of the screen's edge)
    property var from: null

    // the glass it is made of (the Liquid Glass design: Glass.qml), or null: it is drawn flat. By
    // default the one of the item it's in
    property Item glass: parent && parent.glass ? parent.glass : null
    readonly property bool glassy: !!glass && glass.on

    // where its middle is heading: its own place, or the hand while it is held
    property real toX: 0
    property real toY: 0

    // its own place (set when it's made): where it sits, and comes back to when let go
    property real homeX: toX
    property real homeY: toY

    // true while it is held and dragged: it keeps close to the hand, and doesn't drift
    property bool grabbed: false

    // its radius, px
    property real r: 34

    // "seed"       the first circle of every chain
    // "candidate"  can be connected to next
    // "chain"      connected
    // "done"       the chain was completed: the task ran
    // "gone"       leaving (it destroys itself once it has been drawn back in)
    property string role: "candidate"

    // true while the cursor is on it (set by the shell)
    property bool hot: false

    // true while the keys are on it: the shell draws a ring round it, `ringRoom` px off its edge
    // at the outside
    property bool ringed: false
    readonly property real ringRoom: 6

    // when what it stands for last changed by itself (ms: shell.qml, connect)
    property real turnedAt: 0

    // ms before it starts out (so a group comes out one after another, not as one)
    property int delay: 0

    // its travel spring: looser than M3E's (380 / 0.7), so it swings a little past its
    // place and comes back; stiffer while it follows the hand (motion.js: travel, held)
    property real stiffness: grabbed ? Motion.springs.held.stiffness : Motion.springs.travel.stiffness
    property real damping: grabbed ? Motion.springs.held.dampingRatio : Motion.springs.travel.dampingRatio

    // ── afloat ── in its place it drifts a few px round it, each circle on its own beat
    property real drift: 2.6
    property real driftPhase: 0
    readonly property real beat: (homeX * 0.013 + homeY * 0.007) % (Math.PI * 2)
    readonly property bool drifting: started && !grabbed && role !== "gone" && role !== "seed" && !Shared.reduceMotion
    NumberAnimation on driftPhase {
        from: 0; to: Math.PI * 2
        duration: 5200
        loops: Animation.Infinite
        running: root.drifting
    }
    readonly property real driftX: drifting ? drift * Math.sin(driftPhase + beat) : 0
    readonly property real driftY: drifting ? drift * Math.cos(driftPhase * 2 + beat) * 0.7 : 0

    // where its middle is right now, and how big it is right now (0..1 and a little over)
    readonly property real cx: sx.value + driftX
    readonly property real cy: sy.value + driftY
    readonly property real size: Math.max(0, grow.value)

    // ── the wobble ── a very bouncy spring round 0: pushed, it swings the disc long and
    // thin, then short and wide, and rings out. jiggle(0.2) is a swing of about 20%
    SpringValue {
        id: wob
        stiffness: Motion.springs.wobble.stiffness
        dampingRatio: Motion.springs.wobble.dampingRatio
        epsilon: 0.002
    }
    function jiggle(amount) { if (!Shared.reduceMotion) wob.kick(amount * Math.sqrt(wob.stiffness)) }

    // landing squashes it; a touch, joining the chain and the chain being done each push it
    onArrivedChanged: if (arrived) { landed = true; jiggle(-0.2) }
    onHotChanged: if (hot) jiggle(0.1)
    onRoleChanged: {
        if (role === "chain") jiggle(0.26)
        else if (role === "done") jiggle(0.22)
    }

    // picked up, it gives a little; let go, it wobbles as it swings back to its place
    onGrabbedChanged: jiggle(grabbed ? 0.12 : -0.18)

    // true once it is (as good as) in its place: only then can it be dragged onto
    property bool started: false
    readonly property bool arrived: started && Math.hypot(cx - homeX, cy - homeY) < 14

    // what it holds (its icon or picture, then its name) comes once it has first landed there, and is
    // gone before it is drawn back in (the seed has it always: a hand pulls it out)
    property bool landed: fixedSize
    property real held: landed && role !== "gone" ? 1 : 0
    ContentFade on held {}

    SpringValue { id: sx; to: root.toX; stiffness: root.stiffness; dampingRatio: root.damping; epsilon: 0.1 }
    SpringValue { id: sy; to: root.toY; stiffness: root.stiffness; dampingRatio: root.damping; epsilon: 0.1 }

    // the pop: M3E expressive fast (800 / 0.6), so it overshoots a little and settles
    SpringValue {
        id: grow
        to: root.fixedSize ? 1
            : !root.started || root.going ? 0
            : root.role === "chain" || root.role === "done" ? 1.12
            : root.hot ? 1.1 : 1
        stiffness: Motion.springs.pop.stiffness
        dampingRatio: Motion.springs.pop.dampingRatio
        epsilon: 0.002
    }

    // one size always (the drop out of the edge): no pop, no grow on joining or hover; it
    // still squashes and wobbles, which changes its shape, not its size
    property bool fixedSize: false

    // it starts inside the circle it comes out of, at nothing
    Component.onCompleted: {
        sx.snap(from ? from.cx : toX)
        sy.snap(from ? from.cy : toY)
        grow.snap(fixedSize ? 1 : 0)
        if (delay > 0) starter.start()
        else begin()
    }
    function begin() {
        started = true
        sx.start()
        sy.start()
    }
    Timer {
        id: starter
        interval: root.delay
        onTriggered: root.begin()
    }

    // there at once, no travel (the seed, before it is pulled out from somewhere else)
    function jumpTo(x, y) {
        sx.snap(x)
        sy.snap(y)
    }

    // told to go: drawn back into (x, y) (where it came from) as it shrinks, then destroyed
    function leaveInto(x, y) {
        role = "gone"
        hot = false
        back = Qt.point(x, y)
        goner.restart()
    }
    property point back
    property bool going: false
    SequentialAnimation {
        id: goner
        PauseAnimation { duration: 60 }
        ScriptAction { script: { root.toX = root.back.x; root.toY = root.back.y; root.going = true } }
        PauseAnimation { duration: 360 }
        ScriptAction { script: root.destroy() }
    }

    // a ring that runs out from it (it was just connected, or the chain was completed)
    function pulse() { ring.restart() }

    // a task that stays out was just done: it lights up for a moment, with a ring and a wobble
    property bool lit: false
    function flash() {
        lit = true
        unlight.restart()
        pulse()
        jiggle(0.24)
    }
    Timer {
        id: unlight
        interval: 520
        onTriggered: root.lit = false
    }

    // the way it last travelled (degrees): the wobble swings along it
    property real heading: 0

    // a picture to pick (a wallpaper) is a rounded square, so it reads as a picture, not a
    // button; everything else is round
    readonly property real corner: node && node.square ? r * 0.42 : r

    // Settings → Circle shape, M3E shapes: each circle wears a shape of its own from M3E's
    // library (the soft ones: no points), picked by its name, so it always looks the same; a
    // picture stays a rounded square. "" round
    readonly property var softShapes: ["4SidedCookie", "6SidedCookie", "7SidedCookie", "9SidedCookie", "12SidedCookie",
        "Sunny", "VerySunny", "4LeafClover", "8LeafClover", "Flower", "Puffy", "SoftBurst", "Pill", "Oval", "Gem",
        "Pentagon", "Clamshell", "Bun", "Square", "Slanted", "PuffyDiamond"]
    readonly property string shapeName: {
        if (Settings.circleShape !== "m3e" || (node && node.square)) return ""
        const s = node ? node.key || node.label || "" : ""
        let h = 7
        for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 100003
        return softShapes[h % softShapes.length]
    }
    // the shape's outline in this circle's px, `inset` px inside its edge (M3's shapes sit in a
    // 0-100 box, the circle among them 42.11 round its middle)
    function shapeAt(inset) {
        if (shapeName === "") return ""
        const k = (r - inset) / 42.11
        return M3.paths[shapeName].replace(/-?\d+(\.\d+)?/g, n => ((+n - 50) * k + r).toFixed(2))
    }
    readonly property string shapePath: shapeAt(0)
    // its distance from the middle at 48 angles round it, clockwise from 12 o'clock (a share of
    // r): for the music to stretch it by, and for the liquid to meet its edge (reach)
    readonly property var shapeRadii: shapeName === "" ? null : M3.radii(shapeName, 48).map(v => v / 42.11)
    // how far its edge is from its middle (px, at full size) the way of (x, y): r when round; for
    // an M3E shape the nearest its edge comes within 60° either side, so the liquid to it starts
    // inside the shape (a dip and a lobe alike) and not on a circle the shape doesn't fill
    function reach(x, y) {
        if (!shapeRadii) return r
        const n = shapeRadii.length
        const at = Math.round(((Math.atan2(y - cy, x - cx) * 180 / Math.PI + 90 - turn) / 360) * n)
        let least = Infinity
        for (let i = at - n / 6; i <= at + n / 6; i++) least = Math.min(least, shapeRadii[((i % n) + n) % n])
        return r * least
    }

    // ── the music ── the Media circle while something plays (Tree.qml: `music`): it stretches
    // with it, each way round by its own pitch, the highest at 12 o'clock (music.js, Music.qml:
    // how far the loudest stretches it: Settings; 24 points round, so it swells rather than spikes), and
    // it turns, shape and cover as one, a turn in `spinTime` ms (the pitches stay put on the screen)
    readonly property bool music: !!node.music
    readonly property real stretchBy: Settings.musicStretch
    readonly property int spinTime: 16000
    readonly property string blob: music && Music.levels.length > 0 ? MusicPath.blob(r, r, r, Music.levels, stretchBy, shapeRadii ? 48 : 24, shapeRadii, turn) : ""
    property real spin: 0
    NumberAnimation on spin {
        from: 0; to: 360
        duration: root.spinTime
        loops: Animation.Infinite
        running: true
        paused: !root.music || Shared.reduceMotion
    }
    readonly property real turn: music ? spin : 0

    x: cx - r
    y: cy - r
    width: r * 2
    height: r * 2
    z: role === "chain" || role === "done" || role === "seed" ? 2 : ringed ? 1.5 : 1     // (the picked one's name over its neighbours)

    // M3E roles: connected is primary, a finished chain tertiary; a task waiting to be
    // reached is tertiary-container, anything else to pass through secondary-container
    // a circle on offer: Settings → Circle colours (by kind: a task tertiary, a group secondary)
    readonly property string tone: Settings.circleColors === "kind" ? (node.leaf ? "tertiary" : "secondary") : Settings.circleColors
    readonly property color fill: role === "done" || lit ? Colors.tertiary
        : role === "chain" ? Colors.primary
        : role === "seed" ? Colors.primary
        : Settings.frosted(tone === "surface" ? Colors.surface_container_highest : Colors[tone + "_container"])
    // (as glass is painted: Glass.paint)
    readonly property color paint: !glassy ? fill
        : glass.paint(role === "done" || lit ? "done" : role === "chain" || role === "seed" ? "active"
        : tone === "tertiary" && Settings.circleColors === "kind" ? "quiet2" : "quiet")
    readonly property color ink: role === "done" || lit ? Colors.on_tertiary
        : role === "chain" ? Colors.on_primary
        : role === "seed" ? Colors.on_primary
        : tone === "surface" ? Colors.on_surface
        : Colors["on_" + tone + "_container"]

    // ── the liquid to the circle it came out of ── under the discs. A candidate's
    // pinches off as it arrives; a connected one keeps a thread
    // Drawn in the circles' links layer (shell.qml), so it lies under every circle, not only
    // this one: a circle on top (a connected one is) would otherwise cover its neighbours
    // with its neck. It is still this circle's own and goes with it
    Goo {
        readonly property Item linksLayer: root.parent && root.parent.linkLayer ? root.parent.linkLayer : null
        readonly property bool out: root.glassy || !!linksLayer     // (laid out in the window's px)
        parent: root.glassy ? root.glass.shapes : linksLayer || root
        visible: !!root.from
        x: out ? 0 : -root.x
        y: out ? 0 : -root.y
        z: -1
        ax: root.from ? root.from.cx : 0
        ay: root.from ? root.from.cy : 0

        // (a little inside the parent's rim, so the neck's root never pokes out past a
        // parent that is squashed by its wobble)
        ar: root.from ? root.from.reach(root.cx, root.cy) * root.from.size * 0.94 : 0
        bx: root.cx
        by: root.cy
        br: root.reach(ax, ay) * root.size
        color: root.paint

        // a fatter neck than two plain circles would make, and it holds on longer: thick liquid
        spread: 0.62
        snapAt: 2.45

        // connected, a thread stays (px thick; a finished chain's swells)
        thread: root.role === "done" ? 13 : root.role === "chain" ? 9 : 0
        Behavior on thread { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.05 } }
    }

    // the ring
    Rectangle {
        id: ringItem
        anchors.centerIn: parent
        width: root.r * 2
        height: width
        radius: root.corner
        color: "transparent"
        border.width: 3
        border.color: root.shapeName === "" ? root.fill : "transparent"
        opacity: 0
        Shape {
            anchors.fill: parent
            visible: root.shapeName !== ""
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.fill
                strokeWidth: 3
                fillColor: "transparent"
                PathSvg { path: root.shapePath }
            }
        }
        ParallelAnimation {
            id: ring
            NumberAnimation { target: ringItem; property: "scale"; from: 1; to: 2.1; duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            NumberAnimation { target: ringItem; property: "opacity"; from: 0.55; to: 0; duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
        }
    }

    // ── the disc ── stretched along the way it is moving (and squeezed across), like a
    // drop: the faster, the more
    Item {
        id: body
        anchors.fill: parent
        scale: root.size

        readonly property real speed: Math.hypot(sx.velocity, sy.velocity)
        onSpeedChanged: if (speed > 60) root.heading = Math.atan2(sy.velocity, sx.velocity) * 180 / Math.PI

        // long and thin along the way it moves (speed), times the wobble; what it gains
        // one way it gives up the other way, as a drop does
        readonly property real stretch: Math.min(0.26, speed / 3000)
        readonly property real along: (1 + stretch) * (1 + wob.value)
        readonly property real across: 1 / Math.sqrt(Math.max(0.5, along))
        transform: [
            Rotation { origin.x: root.r; origin.y: root.r; angle: -root.heading },
            Scale { origin.x: root.r; origin.y: root.r; xScale: body.along; yScale: body.across },
            Rotation { origin.x: root.r; origin.y: root.r; angle: root.heading }
        ]

        // what it's filled with: on glass, drawn into the window's glass where this one is
        Item {
            parent: root.glassy ? root.glass.shapes : body
            x: root.glassy ? root.x : 0
            y: root.glassy ? root.y : 0
            z: root.glassy ? root.z : -1      // (under the icon, however often it moves)
            width: root.r * 2
            height: root.r * 2
            scale: root.glassy ? body.scale : 1
            transform: [
                Rotation { origin.x: root.r; origin.y: root.r; angle: root.glassy ? -root.heading : 0 },
                Scale { origin.x: root.r; origin.y: root.r; xScale: root.glassy ? body.along : 1; yScale: root.glassy ? body.across : 1 },
                Rotation { origin.x: root.r; origin.y: root.r; angle: root.glassy ? root.heading : 0 }
            ]
            // (stretched by the music: the outline below instead)
            Shape {
                anchors.fill: parent
                rotation: root.turn
                visible: root.blob !== ""
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.paint
                    PathSvg { path: root.blob }
                }
            }
            Shape {
                anchors.fill: parent
                rotation: root.turn
                visible: root.blob === "" && root.shapeName !== ""
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.paint
                    Behavior on fillColor { ColorAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                    PathSvg { path: root.shapePath }
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: root.blob === "" && root.shapeName === ""
                radius: root.corner
                antialiasing: true
                color: root.paint
                Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            }
        }

        // the state layer: a wash of the icon's colour while the cursor is on it
        Shape {
            anchors.fill: parent
            rotation: root.turn
            visible: root.blob === "" && root.shapeName !== ""
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, root.hot && root.role === "candidate" ? 0.1 : 0)
                Behavior on fillColor { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                PathSvg { path: root.shapePath }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: root.blob === "" && root.shapeName === ""
            radius: root.corner
            color: root.ink
            opacity: root.hot && root.role === "candidate" ? 0.1 : 0
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        }

        // a cover fills the circle (what's playing), a rim of the circle's own colour left
        // round it so it still shows what the circle is (on offer, connected, done). The
        // picture is the fill of a plain round Shape: no layers, no effects
        Cover {
            id: cover
            from: root.node.art || ""
            sourceSize: Qt.size(256, 256)
            visible: false
        }
        readonly property bool covered: cover.there && root.role !== "done" && !root.lit
        Shape {
            anchors.fill: parent
            rotation: root.turn
            visible: body.covered
            opacity: root.held
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: "transparent"
                fillItem: body.covered ? cover : null

                // the picture is laid out at its own size from the top-left: fit it to the
                // circle (covering it, centred; as far as the music may stretch it). It turns
                // with the Shape (root.turn)
                readonly property real tw: Math.max(1, cover.implicitWidth)
                readonly property real th: Math.max(1, cover.implicitHeight)
                readonly property real fit: Math.max(root.r * 2 / tw, root.r * 2 / th) * (root.music ? 1 + root.stretchBy : 1)
                fillTransform: PlanarTransform.fromAffineMatrix(fit, 0, 0, fit, root.r - fit * tw / 2, root.r - fit * th / 2)
                PathRectangle {
                    x: 3.5
                    y: 3.5
                    width: root.blob === "" && root.shapeName === "" ? root.r * 2 - 7 : 0
                    height: width
                    radius: Math.max(0, root.corner - 3.5)
                }
                // (stretched by the music: the same outline, the rim's width inside it)
                PathSvg {
                    path: root.blob !== "" ? MusicPath.blob(root.r, root.r, root.r - 3.5, Music.levels, root.stretchBy * root.r / (root.r - 3.5), root.shapeRadii ? 48 : 24, root.shapeRadii, root.turn)
                        : root.shapeAt(3.5)
                }
            }
        }

        // an app shows its own icon instead of a symbol
        Image {
            anchors.centerIn: parent
            visible: !!root.node.image && root.role !== "done" && !root.lit && !body.covered
            width: root.r * 1.15
            height: width
            source: root.node.image || ""
            sourceSize: Qt.size(96, 96)
            smooth: true
            opacity: root.held
        }
        SymbolIcon {
            anchors.centerIn: parent
            visible: !body.covered && (!root.node.image || root.role === "done" || root.lit)
            text: (root.role === "done" || root.lit) && root.node.leaf ? "check" : (root.node.icon || "circle")
            size: root.r * 0.82
            color: root.ink
            opacity: root.held
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        }

        // a dot on the rim: it is on (switched on, connected, playing, the one in use)
        Rectangle {
            readonly property bool shown: !!root.node.on && root.role !== "done" && root.role !== "gone"
            x: root.r * 1.42
            y: root.r * 0.14
            width: 14
            height: 14
            radius: 7
            color: root.role === "chain" ? Colors.tertiary : Colors.primary
            border.width: 2.5
            border.color: Colors.surface_container
            scale: shown && root.landed && !root.going ? 1 : 0
            Behavior on scale { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.005 } }
        }
    }

    // its name, under it, on a pill of the surface so it reads over any wallpaper, with
    // its note (if it has one) smaller below: it comes up once the circle is in its place,
    // goes along with it while it is held, and gives way as it grows or gets its ring
    // (in the shell's names layer, over every circle: a neighbour never covers it)
    Rectangle {
        id: plate
        readonly property Item over: root.parent && root.parent.nameLayer ? root.parent.nameLayer : null
        parent: over || root
        z: root.z
        readonly property string note: root.role === "done" || root.role === "seed" ? "" : (root.node.note || "")
        visible: root.role !== "seed" && label.text !== "" && opacity > 0
        x: (over ? root.x : 0) + root.r - width / 2
        y: (over ? root.y : 0) + root.r * 2 + 6 + root.r * Math.max(0, root.size - 1) + push + (1 - opacity) * 8
        property real push: root.ringed ? root.ringRoom : 0
        Behavior on push { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.05 } }
        width: Math.max(label.width, sub.visible ? sub.width : 0) + 18
        height: words.implicitHeight + 7
        radius: Math.min(height / 2, 13)
        // (a connected one's is solid: its thread runs under it)
        color: root.role === "chain" || root.role === "done" ? Colors.surface_container : Settings.frosted(Colors.surface_container)
        readonly property bool wanted: root.arrived && root.role !== "gone"
        opacity: wanted || words.opacity > 0.02 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        Column {
            id: words
            anchors.centerIn: parent
            opacity: plate.wanted && plate.opacity > 0.98 ? 1 : 0
            ContentFade on opacity {}
            SmoothText {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.role === "done" && root.node.done ? root.node.done : (root.node.label || "")
                width: Math.min(implicitWidth, 150)
                elide: Text.ElideRight
                font.pixelSize: 12
                font.weight: 600
                color: Colors.on_surface
            }
            SmoothText {
                id: sub
                anchors.horizontalCenter: parent.horizontalCenter
                visible: text !== ""
                text: plate.note
                width: Math.min(implicitWidth, 150)
                elide: Text.ElideRight
                font.pixelSize: 11
                font.weight: 500
                color: Colors.on_surface_variant
            }
        }
    }
}
