import QtQuick

// Droplet's own example, made of its own liquid (Goo.qml, linked from droplet/) and moving on
// its springs as edited here. What it shows follows the spring being edited:
//   circles    a drop buds out of the seed, its neck thinning and pinching off as it reaches
//              its place (disconnecting), and is drawn back in (connecting); click it to join
//              the chain (a thread stays), drag it about
//   lock       password drops budding along a row, the keeper riding at its end
//   assistant  the drop pulled out of the top edge, spreading into the bar, the answer card
//              unfolding under it
Item {
    id: scene
    clip: true

    property var values: ({})      // Droplet's springs as edited: { id: { stiffness, dampingRatio } }
    property string picked: ""     // the one being edited
    readonly property string part: /^lock|^keeper$/.test(picked) ? "lock" : /^assistant/.test(picked) ? "assistant" : "circles"
    readonly property string hint: part === "lock" ? "Click to type a letter (a full row clears)"
        : part === "assistant" ? "Click to pull the drop out of the edge, and again to send it back"
        : "Click the big drop to send the small one out or call it back  ·  click the small one to connect it  ·  drag it"
    function sp(id) { return values[id] || null }
    function play() { (part === "lock" ? lock : part === "assistant" ? assist : circles).play(picked) }

    // ── circles ──
    Item {
        id: circles
        anchors.fill: parent
        visible: scene.part === "circles"

        readonly property real ar: Math.min(height * 0.17, 42)
        readonly property real ax: width * 0.28
        readonly property real ay: height * 0.58
        readonly property real br: ar * 0.78
        readonly property real px: width * 0.7
        readonly property real py: height * 0.4
        // it starts inside the seed: the first play buds it out
        property bool out: false
        property bool chain: false
        property bool grabbed: false
        property point hand: Qt.point(0, 0)

        Mover { id: bx; spring: scene.sp(circles.grabbed ? "held" : "travel"); epsilon: 0.1; to: circles.grabbed ? circles.hand.x : circles.out ? circles.px : circles.ax }
        Mover { id: by; spring: scene.sp(circles.grabbed ? "held" : "travel"); epsilon: 0.1; to: circles.grabbed ? circles.hand.y : circles.out ? circles.py : circles.ay }
        Mover { id: grow; spring: scene.sp("pop"); epsilon: 0.002; to: !circles.out ? 0 : circles.chain ? 1.12 : 1 }
        Mover { id: wob; spring: scene.sp("wobble"); epsilon: 0.002 }
        function jiggle(a) { if (wob.spring) wob.kick(a * Math.sqrt(wob.spring.stiffness)) }
        Component.onCompleted: { bx.snap(bx.to); by.snap(by.to); grow.snap(grow.to) }

        // landing squashes it; picked up it gives a little, let go it wobbles home
        readonly property bool arrived: out && !grabbed && Math.hypot(bx.value - px, by.value - py) < 14
        onArrivedChanged: if (arrived) jiggle(-0.2)
        onGrabbedChanged: jiggle(grabbed ? 0.12 : -0.18)
        onChainChanged: jiggle(chain ? 0.26 : 0.14)

        function play(which) {
            if (!out && which !== "travel") { out = true; return }
            if (which === "held") { hand = Qt.point(px + 70, py - 46); grabbed = true; letGo.restart() }
            else if (which === "pop") grow.snap(0)
            else if (which === "wobble") jiggle(0.24)
            else out = !out
        }
        Timer { id: letGo; interval: 650; onTriggered: circles.grabbed = false }

        readonly property color fill: chain ? Colors.primary : Colors.secondary_container
        readonly property color ink: chain ? Colors.on_primary : Colors.on_secondary_container

        // the liquid between them, under both discs
        Goo {
            anchors.fill: parent
            ax: circles.ax
            ay: circles.ay
            ar: circles.ar * 0.94
            bx: bx.value
            by: by.value
            br: circles.br * Math.max(0, grow.value)
            color: circles.fill
            spread: 0.62
            snapAt: 2.45
            thread: circles.chain ? 9 : 0
            Behavior on thread { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
        }
        // the seed
        Rectangle {
            width: circles.ar * 2
            height: width
            radius: width / 2
            x: circles.ax - circles.ar
            y: circles.ay - circles.ar
            color: Colors.primary
            SymbolIcon { anchors.centerIn: parent; text: "water_drop"; filled: true; size: circles.ar * 0.8; color: Colors.on_primary }
        }
        // the drop: long and thin along the way it moves, times the wobble (what it gains one
        // way it gives up the other, as a drop does)
        Item {
            id: drop
            readonly property real r: circles.br * Math.max(0, grow.value)
            readonly property real speed: Math.hypot(bx.velocity, by.velocity)
            property real heading: 0
            onSpeedChanged: if (speed > 60) heading = Math.atan2(by.velocity, bx.velocity) * 180 / Math.PI
            readonly property real along: (1 + Math.min(0.26, speed / 3000)) * (1 + wob.value)
            readonly property real across: 1 / Math.sqrt(Math.max(0.5, along))
            x: bx.value - circles.br
            y: by.value - circles.br
            width: circles.br * 2
            height: width
            visible: r > 0.5
            transform: [
                Rotation { origin.x: circles.br; origin.y: circles.br; angle: -drop.heading },
                Scale { origin.x: circles.br; origin.y: circles.br; xScale: drop.along; yScale: drop.across },
                Rotation { origin.x: circles.br; origin.y: circles.br; angle: drop.heading }
            ]
            Rectangle {
                anchors.centerIn: parent
                width: drop.r * 2
                height: width
                radius: width / 2
                color: circles.fill
                SymbolIcon { anchors.centerIn: parent; text: "bolt"; filled: true; size: Math.max(1, drop.r * 0.9); color: circles.ink }
            }
        }
        MouseArea {
            anchors.fill: parent
            property point downAt
            property bool onDrop: false
            property bool dragged: false
            hoverEnabled: true
            cursorShape: Math.hypot(mouseX - bx.value, mouseY - by.value) <= drop.r || Math.hypot(mouseX - circles.ax, mouseY - circles.ay) <= circles.ar ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
                downAt = Qt.point(mouse.x, mouse.y)
                dragged = false
                onDrop = circles.out && Math.hypot(mouse.x - bx.value, mouse.y - by.value) <= drop.r + 4
            }
            onPositionChanged: mouse => {
                if (!pressed || !onDrop) return
                if (!dragged && Math.hypot(mouse.x - downAt.x, mouse.y - downAt.y) > 6) { dragged = true; circles.grabbed = true }
                if (dragged) circles.hand = Qt.point(mouse.x, mouse.y)
            }
            onReleased: mouse => {
                if (dragged) { circles.grabbed = false; return }
                if (onDrop) circles.chain = !circles.chain
                else if (Math.hypot(mouse.x - circles.ax, mouse.y - circles.ay) <= circles.ar) circles.out = !circles.out
            }
        }
    }

    // ── lock: the password row ──
    Item {
        id: lock
        anchors.fill: parent
        visible: scene.part === "lock"

        readonly property int most: 6
        readonly property real gap: 30
        readonly property real dr: 10
        readonly property real cy: height * 0.58
        property int count: 3
        function homeX(i) { return width / 2 + (i - (count - 1) / 2) * gap }
        readonly property real endX: width / 2 + (count - 1) / 2 * gap

        function play(which) { count = 0; typing.restart() }
        Timer { id: typing; interval: 170; repeat: true; onTriggered: if (lock.count < lock.most) lock.count++; else stop() }

        Repeater {
            id: drops
            model: lock.most
            Item {
                id: d
                required property int index
                readonly property bool alive: index < lock.count
                readonly property real cx: dpx.value
                readonly property real r: lock.dr * Math.max(0, dgrow.value)
                // each buds out of the one before it, then slides to its place in the row
                onAliveChanged: if (alive) dpx.snap(index > 0 ? drops.itemAt(index - 1).cx : lock.width / 2)
                Mover { id: dpx; spring: scene.sp("lockSlide"); epsilon: 0.1; to: lock.homeX(d.index) }
                Mover { id: dgrow; spring: scene.sp("lockGrow"); epsilon: 0.002; to: d.alive ? 1 : 0 }
                Component.onCompleted: { prev = index > 0 ? drops.itemAt(index - 1) : null; dpx.snap(dpx.to); dgrow.snap(dgrow.to) }

                // the one before it (set once made: a Repeater's items aren't a binding's to watch)
                property Item prev: null
                Goo {
                    readonly property Item prev: d.prev
                    parent: lock
                    anchors.fill: parent
                    visible: !!prev && d.r > 1 && prev.r > 1
                    ax: prev ? prev.cx : 0
                    ay: lock.cy
                    ar: prev ? prev.r : 0
                    bx: d.cx
                    by: lock.cy
                    br: d.r
                    color: Colors.primary
                    spread: 0.6
                    snapAt: 1.3
                }
                Rectangle {
                    parent: lock
                    visible: d.r > 0.5
                    width: d.r * 2
                    height: width
                    radius: width / 2
                    x: d.cx - d.r
                    y: lock.cy - d.r
                    color: Colors.primary
                }
            }
        }
        // the keeper: Droplet's mascot, riding along at the end of the drops
        Mover { id: kx; spring: scene.sp("keeper"); epsilon: 0.1; to: lock.count > 0 ? lock.endX + lock.gap + 12 : lock.width / 2 - 28 }
        Mover { id: ky; spring: scene.sp("keeper"); epsilon: 0.1; to: lock.cy - 28 - (lock.count > 0 ? 0 : 54) }
        Component.onCompleted: { kx.snap(kx.to); ky.snap(ky.to) }
        Mascot {
            id: keeper
            kind: "droplet"
            width: 56
            height: 56
            x: kx.value
            y: ky.value
            body: Colors.primary_container
            ink: Colors.on_primary_container
            eyeWhite: Colors.primary_fixed
            pupil: Colors.on_primary_fixed
            accent: Colors.primary
            happyColor: Colors.tertiary_container
            sadColor: Colors.secondary_container
            angryColor: Colors.error_container
            look: Qt.point(0, -0.35)
            shy: lock.count > 0
            shySide: 1
            property int was: 0
            Connections {
                target: lock
                function onCountChanged() { keeper.react(lock.count > keeper.was ? "type" : "delete"); keeper.was = lock.count }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: { typing.stop(); lock.count = lock.count >= lock.most ? 0 : lock.count + 1 }
        }
    }

    // ── assistant: the drop out of the top edge, the bar, the card ──
    Item {
        id: assist
        anchors.fill: parent
        visible: scene.part === "assistant"

        readonly property real dropR: 22
        readonly property real edgeR: 60
        readonly property real pullOut: Math.min(80, height * 0.3)
        readonly property real barHeight: 54
        readonly property real wideW: Math.min(420, width * 0.8)
        readonly property real cardH: Math.max(40, Math.min(130, height - pullOut - barHeight / 2 - 24))
        readonly property real cardDropR: 14
        readonly property real cx: width / 2
        // home: in the edge; pulled: following the pull past its place; open: in its place
        property string phase: "home"
        property bool spreadOn: false
        property bool cardOn: false

        Mover {
            id: dy
            epsilon: 0.1
            spring: scene.sp(assist.phase === "pulled" ? "assistantDrop" : assist.phase === "open" ? "assistantRise" : "assistantReturn")
            to: assist.phase === "home" ? -assist.dropR * 1.2 : assist.phase === "pulled" ? assist.pullOut + 34 : assist.pullOut
        }
        Mover { id: spread; spring: scene.sp("assistantSpread"); epsilon: 0.002; to: assist.spreadOn ? 1 : 0 }
        Mover { id: card; spring: scene.sp("assistantCard"); epsilon: 0.002; to: assist.cardOn ? 1 : 0 }
        Component.onCompleted: dy.snap(dy.to)

        function toggle() {
            steps.stop()
            if (phase === "home") { phase = "pulled"; steps.n = 0 } else { cardOn = false; steps.n = 10 }
            steps.restart()
        }
        function play(which) { toggle() }
        // the rest of the way out, or home, a step at a time (as a pull, a release, the bar)
        Timer {
            id: steps
            property int n: 0
            interval: 240
            onTriggered: {
                if (n === 0) { assist.phase = "open"; n = 1; restart() }
                else if (n === 1) { assist.spreadOn = true; n = 2; restart() }
                else if (n === 2) assist.cardOn = true
                else if (n === 10) { assist.spreadOn = false; n = 11; restart() }
                else if (n === 11) assist.phase = "home"
            }
        }

        readonly property real barW: 2 * dropR + (wideW - 2 * dropR) * spread.value
        readonly property real barH: 2 * dropR + (barHeight - 2 * dropR) * Math.min(1.1, spread.value)

        // the screen's edge, and the liquid from it to the drop: it stretches as the drop is
        // pulled and pinches off about where it comes free (and joins again on the way home)
        Rectangle { width: parent.width; height: 3; color: Colors.outline_variant; opacity: 0.6 }
        Goo {
            anchors.fill: parent
            visible: dy.value > -assist.dropR && spread.value < 0.3
            ax: assist.cx
            ay: -assist.edgeR
            ar: assist.edgeR
            bodyA: true
            bx: assist.cx
            by: dy.value
            br: assist.dropR
            color: bar.color
            spread: 0.7
            snapAt: (assist.pullOut - assist.dropR + assist.edgeR + 4) / (assist.edgeR + assist.dropR)
        }
        // the card's own drop out of the bar's underside
        Goo {
            anchors.fill: parent
            visible: card.value > 0.02 && card.value < 0.75
            ax: assist.cx
            ay: bar.y + bar.height - assist.cardDropR
            ar: assist.cardDropR
            bodyA: true
            bx: assist.cx
            by: cardBox.y + Math.min(cardBox.height / 2, assist.cardDropR)
            br: assist.cardDropR
            color: cardBox.color
            spread: 0.7
            snapAt: 2.2
        }
        Rectangle {
            id: cardBox
            width: assist.wideW
            height: Math.max(0, assist.cardH * card.value)
            x: assist.cx - width / 2
            y: bar.y + bar.height + 10
            radius: Math.min(22, height / 2)
            color: Colors.surface_container_lowest
            visible: card.value > 0.01
            clip: true
            Column {
                x: 18
                y: 16
                spacing: 9
                opacity: Math.max(0, Math.min(1, (card.value - 0.5) * 2))
                Repeater {
                    model: [0.86, 0.72, 0.5]
                    Rectangle { required property real modelData; width: (assist.wideW - 36) * modelData; height: 9; radius: 4.5; color: Colors.surface_container_highest }
                }
            }
        }
        Rectangle {
            id: bar
            width: assist.barW
            height: assist.barH
            x: assist.cx - width / 2
            y: dy.value - height / 2
            radius: height / 2
            color: Colors.surface_container_lowest
            border.width: 1
            border.color: Colors.outline_variant
            visible: dy.value > -assist.dropR * 1.5
            SmoothText {
                anchors.verticalCenter: parent.verticalCenter
                x: 22
                text: "Ask Droplet"
                color: Colors.on_surface_variant
                font.family: Look.font
                font.pixelSize: 14
                opacity: Math.max(0, Math.min(1, (spread.value - 0.6) * 2.5))
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: assist.toggle() }
    }
}
