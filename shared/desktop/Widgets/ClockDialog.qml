import QtQuick
import Quickshell
import "../../"
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/primitives/m3shapes.js" as M3
import "../../core/keynav.js" as Nav
import "../timekeeper.js" as Sums

// Beside the desktop clock (a click on it): a timer, a stopwatch that can take breaks, and an alarm, each on
// the clock's own face with its hands. Turn a hand to set the timer or the alarm (the wheel: a minute at a
// time). desktop/Timekeeper.qml counts; this only shows it.
// Keys: left / right the page, up / down a minute (Page Up / Page Down 10, on the alarm an hour), digits type it
// ("25", "730"), Space or Enter start and stop, R starts over, B the breaks, Escape closes.
Primitives.SquircleMask {
    id: root
    property string page: "timer"     // "timer", "stopwatch", "alarm"
    signal picked(string page)
    signal closed()
    property bool open: false

    implicitWidth: 248
    implicitHeight: 396
    glass: true
    color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
    radius: Vars.corner(28)
    antialiasing: true

    Component.onCompleted: { Timekeeper.watchers++; Timekeeper.look() }
    Component.onDestruction: Timekeeper.watchers--

    // what rings. Stopped, it closes as it was: its words and buttons don't change on the way out
    property string rang: Timekeeper.ringing
    readonly property string rings: Timekeeper.ringing
    onRingsChanged: Qt.callLater(hear)
    onOpenChanged: hear()
    function hear() { if (open || rings !== "") rang = rings }
    readonly property bool ringing: rang !== ""
    readonly property bool resting: page === "stopwatch" && Timekeeper.watch.resting
    readonly property bool settable: page === "alarm" || page === "timer" && !Timekeeper.timing

    // what the hands and the words show
    readonly property real shownMs: page === "timer" ? (rang === "timer" ? 0 : Timekeeper.timerLeft) : resting ? Timekeeper.watch.left : Timekeeper.watch.worked
    readonly property int shownSeconds: page === "timer" || resting ? Math.ceil(shownMs / 1000) : Math.floor(shownMs / 1000)
    function timeOfDay(minutes) {
        const d = new Date(2000, 0, 1, 0, minutes)
        return Qt.formatTime(d, Shared.lockTime === "24" ? "HH:mm" : "h:mm AP")
    }
    function inWords(ms) {
        const m = Math.ceil(ms / Sums.MINUTE), h = Math.floor(m / 60)
        return (h ? h + " h " : "") + (m % 60 || !h ? m % 60 + " min" : "")
    }
    readonly property string words: {
        if (rang === "timer" && page === "timer") return "Time's up"
        if (rang === "alarm" && page === "alarm") return "It's time"
        if (page === "timer") return Timekeeper.timing ? "Timer" : Timekeeper.timerPaused ? "Paused" : "Turn the hand, or type it"
        if (page === "alarm") return Timekeeper.alarmOn ? "Rings in " + inWords(Timekeeper.alarmLeft) : "Off · turn a hand, or type it"
        if (!Timekeeper.breakEvery) return "No breaks"
        if (resting) return "Break · back to it at 0:00"
        return Timekeeper.watching ? "Break in " + inWords(Timekeeper.watch.left) : Timekeeper.breakEvery + " min, then a " + Timekeeper.breakEvery / 5 + " min break"
    }

    // ── the keys ──
    focus: true
    Keys.onPressed: e => e.accepted = key(e)
    readonly property var pages: ["timer", "stopwatch", "alarm"]
    property string typed: ""
    Timer { id: typing; interval: 1500; onTriggered: root.typed = "" }
    onPageChanged: typed = ""
    function step(by) { if (settable) turner.put((page === "alarm" ? Timekeeper.alarm : Timekeeper.timerMinutes) + by) }
    function reset() { if (page === "alarm" || ringing) return; again.turn(); page === "timer" ? Timekeeper.resetTimer() : Timekeeper.resetWatch() }
    function key(e) {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false
        const far = page === "alarm" ? 60 : 10, at = pages.indexOf(page)
        if (e.key === Qt.Key_Escape) { if (ringing) main.activate(); else closed() }
        else if (e.key === Qt.Key_Left) picked(pages[(at + 2) % 3])
        else if (e.key === Qt.Key_Right) picked(pages[(at + 1) % 3])
        else if (e.key === Qt.Key_Up) step(1)
        else if (e.key === Qt.Key_Down) step(-1)
        else if (e.key === Qt.Key_PageUp) step(far)
        else if (e.key === Qt.Key_PageDown) step(-far)
        else if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (!Nav.activate(Window.activeFocusItem)) main.activate() }
        else if (e.key === Qt.Key_R || e.key === Qt.Key_Backspace) reset()
        else if (e.key === Qt.Key_B && page === "stopwatch") Timekeeper.nextBreaks()
        else if (/^[0-9]$/.test(e.text) && settable) {
            typed = (typed + e.text).slice(-4)
            typing.restart()
            const m = Sums.typed(typed, page === "alarm")
            if (m >= 0) turner.put(m)
        }
        else return false
        return true
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8
        opacity: root.open ? 1 : 0
        Primitives.PanelFade on opacity {}

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: [["timer", "hourglass_top"], ["stopwatch", "timer"], ["alarm", "alarm"]]
                Primitives.IconButton {
                    required property var modelData
                    icon: modelData[1]
                    iconSize: 22
                    selected: root.page === modelData[0]
                    onClicked: root.picked(modelData[0])
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData[0]
                }
            }
        }

        // the face: the clock's shape, its ticks, its hands and its dot
        Item {
            id: face
            width: 184
            height: 184
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property string path: M3.paths[Vars.clockShape] || M3.paths.Circle
            readonly property real dial: width * Math.min(...M3.radii(path, 72)) / 50 * 0.88
            readonly property color fill: root.resting ? Theme.tertiary_container : Theme.secondary_container

            Image {
                anchors.fill: parent
                sourceSize: Qt.size(width, height)
                readonly property color c: Theme.part(face.fill, true, true)
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + face.path
                    + "' fill='rgb(" + [c.r, c.g, c.b].map(v => Math.round(v * 255)).join(",") + ")' fill-opacity='" + c.a + "'/></svg>"
            }

            Repeater {
                model: Vars.clockShowTicks ? 12 : 0
                Item {
                    required property int index
                    anchors.centerIn: parent
                    width: face.dial
                    height: face.dial
                    rotation: index * 30
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.index % 3 ? 2 : 3
                        height: parent.index % 3 ? 6 : 12
                        radius: width / 2
                        antialiasing: true
                        color: root.resting ? Theme.on_tertiary_container : Theme.on_secondary_container
                        opacity: parent.index % 3 ? 0.7 : 1
                    }
                }
            }

            component Hand: Item {
                id: hand
                property real thick: Vars.clockHandThickness * face.dial / 180
                property real reach: 0.38
                property bool held: false      // the mouse has it
                property color color
                anchors.centerIn: parent
                Behavior on rotation {
                    enabled: !turner.pressed
                    RotationAnimation { direction: RotationAnimation.Shortest; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
                }
                Rectangle {
                    width: hand.thick * (hand.held ? 1.3 : 1)
                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    height: face.dial * hand.reach
                    radius: width / 2
                    antialiasing: true
                    color: hand.color
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.verticalCenter
                    anchors.bottomMargin: -width / 2
                }
            }
            Hand {
                // (it grows out of the middle on the alarm's page)
                visible: reach > 0.02
                thick: Vars.clockHandThickness * 1.6 * face.dial / 180
                reach: root.page === "alarm" ? 0.26 : 0
                Behavior on reach { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                held: turner.pressed && turner.hours
                color: Theme.primary
                rotation: Timekeeper.alarm / 2 % 360
            }
            Hand {
                color: Theme.secondary
                held: turner.pressed && !turner.hours
                rotation: (root.page === "alarm" ? Timekeeper.alarm : root.shownSeconds / 60) % 60 * 6
            }
            // the dot: the seconds
            Item {
                anchors.centerIn: parent
                visible: dot.scale > 0.02
                rotation: root.shownSeconds % 60 * 6
                Behavior on rotation { RotationAnimation { direction: RotationAnimation.Shortest; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Rectangle {
                    id: dot
                    scale: root.page === "alarm" ? 0 : 1
                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                    width: 14
                    height: 14
                    radius: 7
                    antialiasing: true
                    color: Theme.tertiary
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.verticalCenter
                    anchors.bottomMargin: face.dial * 0.4
                }
            }

            // turning a hand: as far as the mouse goes round. The timer has the one; on the alarm it's the hand
            // nearer the press (its hour hand goes hour by hour, past 12 into the other half of the day)
            MouseArea {
                id: turner
                anchors.fill: parent
                enabled: root.settable
                cursorShape: !enabled ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real last: 0
                property real gone: 0      // degrees turned so far
                property int from: 0       // what it was set to at the press
                property bool hours: false
                function angle(m) { return Math.atan2(m.x - width / 2, height / 2 - m.y) * 180 / Math.PI }
                onPressed: mouse => {
                    last = angle(mouse)
                    gone = 0
                    from = root.page === "alarm" ? Timekeeper.alarm : Math.ceil(Timekeeper.timerLeft / Sums.MINUTE)
                    const off = a => Math.abs(Sums.turned(last, a))
                    hours = root.page === "alarm" && off(from / 2) < off(from * 6)
                }
                onPositionChanged: mouse => {
                    if (!pressed || !root.settable) return
                    const a = angle(mouse)
                    gone += Sums.turned(last, a)
                    last = a
                    if (Math.abs(gone) < 3) return
                    if (root.page === "timer") put(from + Math.round(gone / 6))
                    else put(hours ? from + Math.round(gone / 30) * 60 : Math.round((from + gone / 6) / 5) * 5)
                }
                function put(minutes) {
                    const was = root.page === "alarm" ? Timekeeper.alarm : Timekeeper.timerMinutes
                    if (root.page === "alarm") Timekeeper.setAlarm(minutes)
                    else Timekeeper.setTimer(minutes)
                    if (was !== (root.page === "alarm" ? Timekeeper.alarm : Timekeeper.timerMinutes)) Sounds.tick()
                }
                property real wheelSum: 0
                onWheel: wheel => {
                    wheelSum += wheel.angleDelta.y
                    const n = Math.trunc(wheelSum / 120)
                    wheelSum -= n * 120
                    if (n) put((root.page === "alarm" ? Timekeeper.alarm : Timekeeper.timerMinutes) + n)
                }
            }

            // it shakes while it rings
            SequentialAnimation on rotation {
                running: root.ringing && !Vars.reduceMotion
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 5; duration: 70; easing.type: Easing.InOutSine }
                NumberAnimation { to: -5; duration: 140; easing.type: Easing.InOutSine }
                NumberAnimation { to: 4; duration: 120; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 90; easing.type: Easing.InOutSine }
                PauseAnimation { duration: 900 }
            }
        }

        Column {
            width: parent.width
            QsText { id: figures; visible: false; font.pixelSize: 36; font.features: ({ "tnum": 1 }); setWeight: 700 }
            RollText {
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.role: Accessible.StaticText
                Accessible.name: text
                text: root.page === "alarm" ? root.timeOfDay(Timekeeper.alarm) : Sums.clock(root.shownMs, root.page === "timer" || root.resting)
                color: root.page === "alarm" && !Timekeeper.alarmOn && !root.ringing ? Theme.on_surface_variant : Theme.on_surface
                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                font: figures.font
            }
            QsText {
                id: line
                // new words fade in; a number counting in them doesn't
                readonly property string gist: root.words.replace(/\d+/g, "")
                onGistChanged: fresh.restart()
                NumberAnimation { id: fresh; target: line; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.words
                color: Theme.on_surface_variant
                font.pixelSize: 14
                setWeight: 500
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            // (they make room for each other, and a new one grows in)
            move: Transition { NumberAnimation { properties: "x"; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            add: Transition { NumberAnimation { properties: "scale,opacity"; from: 0; to: 1; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

            // start and pause, on and off; while it rings: stop
            Primitives.Squircle {
                id: main
                readonly property bool on: root.page === "timer" ? Timekeeper.timing : root.page === "stopwatch" ? Timekeeper.watching : Timekeeper.alarmOn
                readonly property string what: root.ringing ? "Stop" : root.page === "alarm" ? (on ? "Turn off" : "Turn on") : on ? "Pause" : "Start"
                width: root.ringing ? 160 : 96
                height: 48
                radius: press.pressed ? 12 : on || root.ringing ? 16 : 24
                antialiasing: true
                color: root.ringing ? Theme.tertiary : Theme.primary
                Behavior on width { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Accessible.role: Accessible.Button
                Accessible.name: what
                activeFocusOnTab: true
                Primitives.FocusRing {}
                function activate() {
                    glyph.pop()
                    Sounds.play(root.ringing || on ? "off" : "on")
                    if (root.ringing) Timekeeper.hush()
                    else if (root.page === "timer") Timekeeper.toggleTimer()
                    else if (root.page === "stopwatch") Timekeeper.toggleWatch()
                    else Timekeeper.toggleAlarm()
                }
                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                SymbolIcon {
                    id: glyph
                    anchors.centerIn: parent
                    size: 26
                    filled: true
                    text: root.ringing ? "stop" : root.page === "alarm" ? (main.on ? "alarm_off" : "alarm_on") : main.on ? "pause" : "play_arrow"
                    color: root.ringing ? Theme.on_tertiary : Theme.on_primary
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.ringing ? Theme.on_tertiary : Theme.on_primary
                    opacity: press.pressed ? 0.1 : press.containsMouse ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                }
                MouseArea {
                    id: press
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: main.activate()
                }
            }
            Primitives.IconButton {
                id: again
                // its arrow goes round as the hands go back
                function turn() { if (!Vars.reduceMotion) round.restart() }
                NumberAnimation { id: round; target: again.glyph; property: "rotation"; from: 360; to: 0; duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow }
                visible: root.page !== "alarm" && !root.ringing
                size: 48
                iconSize: 24
                icon: "replay"
                Accessible.role: Accessible.Button
                Accessible.name: "Reset"
                onClicked: root.reset()
            }
            // breaks: none, 5 min every 25, 10 min every 50
            Primitives.IconButton {
                visible: root.page === "stopwatch" && !root.ringing
                size: 48
                iconSize: 24
                icon: "coffee"
                selected: Timekeeper.breakEvery > 0
                Accessible.role: Accessible.Button
                Accessible.name: "Breaks: " + (Timekeeper.breakEvery ? "every " + Timekeeper.breakEvery + " minutes" : "none")
                onClicked: Timekeeper.nextBreaks()
            }
        }
    }
}
