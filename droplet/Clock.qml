import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "clock.js" as Week
import "m3shapes.js" as Shapes
import "motion.js" as Motion
import "dial-e/controlcenter" as Dial

// The clock on the desktop (Settings app → Droplet → Clock), M3E's clock widget as a drop: M3's
// 12-sided cookie on primary container with the hands (or the hours over the minutes), the day
// and the date round the inside of its rim (the week across from them), and the seconds a dot
// that runs round the rim. Each part is off or says it its own way (Settings.clockTime,
// clockWeekday, clockDate, clockWeek); with none on there is no clock. It floats like Droplet's
// circles: it drifts a little, wobbles when the mouse touches it, stretches as it moves. Pick it
// up and put it down anywhere: it stays there. It sits on the desktop, under the windows, or
// (Settings.clockPlace "circles") comes with the circles, over everything, while they're out.
PanelWindow {
    id: win

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "droplet-clock"
    // (with the circles: over the windows with them, Settings.clockPlace)
    WlrLayershell.layer: Settings.clockPlace === "circles" ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // only the clock takes the mouse
    mask: Region { item: hit }

    // the screen's size (the window's own may have none yet)
    readonly property real sw: screen ? screen.width : width
    readonly property real sh: screen ? screen.height : height

    // ── settings ── px: the face's radius, and the digits' size
    readonly property real faceR: 88
    readonly property real digitSize: 44

    // ── what it says ── (the seconds only tick while they're shown)
    readonly property string time: Settings.clockTime
    readonly property bool hands: time === "hands" || time === "hands-s"
    readonly property bool ticking: time.endsWith("s")
    SystemClock {
        id: clock
        precision: win.ticking ? SystemClock.Seconds : SystemClock.Minutes
    }
    readonly property var now: clock.date
    readonly property string hours: time === "off" || hands ? "" : time.startsWith("12") ? String(now.getHours() % 12 || 12) : Qt.formatTime(now, "HH")
    readonly property string minutes: Qt.formatTime(now, "mm")
    readonly property string day: [
        Settings.clockWeekday === "off" ? "" : Qt.formatDate(now, Settings.clockWeekday === "full" ? "dddd" : "ddd"),
        Settings.clockDate === "off" ? "" : Qt.formatDate(now, Settings.clockDate === "day" ? "d" : Settings.clockDate === "long" ? "d MMMM"
            : Settings.clockDate === "numbers" ? Qt.locale().dateFormat(Locale.ShortFormat) : "d MMM")
    ].filter(w => w !== "").join(" ")
    readonly property string week: Settings.clockWeek ? "Week " + Week.week(now) : ""

    // ── where it floats ── its place (shares of the screen), or under the hand while it's
    // carried (it keeps where it was taken hold of)
    property bool carried: false
    property real carryX: 0
    property real carryY: 0
    property point grip: Qt.point(0, 0)
    SpringValue {
        id: sx
        to: win.carried ? win.carryX : Settings.clockX * win.sw
        stiffness: Motion.springs.held.stiffness
        dampingRatio: Motion.springs.held.dampingRatio
        epsilon: 0.1
    }
    SpringValue {
        id: sy
        to: win.carried ? win.carryY : Settings.clockY * win.sh
        stiffness: Motion.springs.held.stiffness
        dampingRatio: Motion.springs.held.dampingRatio
        epsilon: 0.1
    }
    Component.onCompleted: { sx.snap(sx.to); sy.snap(sy.to) }

    // afloat: a few px round its place
    property real driftPhase: 0
    NumberAnimation on driftPhase {
        from: 0; to: Math.PI * 2
        duration: 5600
        loops: Animation.Infinite
        running: !win.carried
    }
    readonly property real cx: sx.value + (carried ? 0 : 2.4 * Math.sin(driftPhase))
    readonly property real cy: sy.value + (carried ? 0 : 1.8 * Math.cos(driftPhase * 2))

    // the wobble (motion.js: wobble), and the stretch along the way it moves
    SpringValue {
        id: wob
        stiffness: Motion.springs.wobble.stiffness
        dampingRatio: Motion.springs.wobble.dampingRatio
        epsilon: 0.002
    }
    function jiggle(amount) { wob.kick(amount * Math.sqrt(wob.stiffness)) }
    property bool hot: false
    onHotChanged: if (hot) jiggle(0.08)
    property real heading: 0
    readonly property real speed: Math.hypot(sx.velocity, sy.velocity)
    onSpeedChanged: if (speed > 60) heading = Math.atan2(sy.velocity, sx.velocity) * 180 / Math.PI
    readonly property real along: (1 + Math.min(0.2, speed / 3200)) * (1 + wob.value)
    readonly property real across: 1 / Math.sqrt(Math.max(0.5, along))

    Item {
        id: face
        readonly property real r: win.faceR
        x: win.cx - r
        y: win.cy - r
        width: 2 * r
        height: 2 * r
        transform: [
            Rotation { origin.x: face.r; origin.y: face.r; angle: -win.heading },
            Scale { origin.x: face.r; origin.y: face.r; xScale: win.along; yScale: win.across },
            Rotation { origin.x: face.r; origin.y: face.r; angle: win.heading }
        ]

        // the cookie (its path is drawn in a 100 px box, its scallops' tips 42.9 from the middle),
        // and the state layer over it while the mouse is on it
        Shape {
            id: cookie
            readonly property real k: face.r / 42.9
            x: face.r - 50 * k
            y: face.r - 50 * k
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: Colors.primary_container
                scale: Qt.size(cookie.k, cookie.k)
                PathSvg { path: Shapes.paths["12SidedCookie"] }
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: Qt.rgba(Colors.on_primary_container.r, Colors.on_primary_container.g, Colors.on_primary_container.b, win.hot ? 0.08 : 0)
                scale: Qt.size(cookie.k, cookie.k)
                PathSvg { path: Shapes.paths["12SidedCookie"] }
            }
        }

        // the hands (hour, minute): round-ended bars from the middle, a little tick past each
        // new minute
        Repeater {
            model: win.hands ? 2 : 0
            Item {
                id: hand
                required property int index
                readonly property real w: face.r * 0.12
                readonly property real len: face.r * (index === 0 ? 0.36 : 0.58)
                readonly property real deg: index === 0 ? (win.now.getHours() % 12) * 30 + win.now.getMinutes() * 0.5 : win.now.getMinutes() * 6
                x: face.r - w / 2
                y: face.r - len
                width: w
                height: len + w / 2
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    antialiasing: true
                    color: Colors.on_primary_container
                }
                transform: Rotation {
                    origin.x: hand.w / 2
                    origin.y: hand.len
                    angle: hand.deg
                    Behavior on angle { RotationAnimation { direction: RotationAnimation.Clockwise; duration: 420; easing.type: Easing.OutBack } }
                }
            }
        }

        // or the hours over the minutes, the minutes in the stronger colour
        Column {
            visible: win.hours !== ""
            anchors.centerIn: parent
            spacing: -win.digitSize * 0.2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.hours
                font.pixelSize: win.digitSize
                font.weight: 800
                font.features: ({ "tnum": 1 })
                color: Colors.on_primary_container
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.minutes
                font.pixelSize: win.digitSize
                font.weight: 800
                font.features: ({ "tnum": 1 })
                color: Colors.primary
            }
        }

        // the day and the date round the inside of the rim (top left), the week across from them
        Dial.CurvedText {
            text: win.day
            cx: face.r
            cy: face.r
            radius: face.r * 0.68
            centerDeg: 225
            maxDeg: 130
            font.pixelSize: 13
            font.weight: 650
            color: Colors.on_primary_container
        }
        Dial.CurvedText {
            text: win.week
            cx: face.r
            cy: face.r
            radius: face.r * 0.68
            centerDeg: 45
            maxDeg: 80
            font.pixelSize: 13
            font.weight: 650
            color: Colors.on_primary_container
        }

        // the seconds: a dot that runs round inside the scallops (outside the words), a notch a second
        Item {
            visible: win.ticking
            anchors.fill: parent
            rotation: win.now.getSeconds() * 6
            // (always on round, 59 to 0 too)
            Behavior on rotation { RotationAnimation { direction: RotationAnimation.Clockwise; duration: 260; easing.type: Easing.OutBack } }
            Rectangle {
                width: face.r * 0.12
                height: width
                radius: width / 2
                x: face.r - width / 2
                y: face.r * 0.17 - height / 2
                color: Colors.primary
            }
        }
    }

    // what takes the mouse: the clock (its square, a little more)
    Item {
        id: hit
        x: win.cx - win.faceR - 8
        y: win.cy - win.faceR - 8
        width: 2 * win.faceR + 16
        height: width
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onContainsMouseChanged: win.hot = containsMouse
        onPositionChanged: mouse => {
            if (!win.carried) return
            win.carryX = Math.max(0, Math.min(win.sw, mouse.x - win.grip.x))
            win.carryY = Math.max(0, Math.min(win.sh, mouse.y - win.grip.y))
        }
        onPressed: mouse => {
            win.grip = Qt.point(mouse.x - sx.value, mouse.y - sy.value)
            win.carryX = sx.value
            win.carryY = sy.value
            win.carried = true
            win.jiggle(0.12)
        }
        onReleased: {
            if (!win.carried) return
            Settings.placeClock(win.carryX / win.sw, win.carryY / win.sh)
            win.carried = false
            win.jiggle(-0.16)
        }
    }
}
