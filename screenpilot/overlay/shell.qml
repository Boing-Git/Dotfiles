// screenpilot's overlay: a Quickshell instance of its own, started and kept running by
// screenpilotd (qs -p <this folder>), so it works with whichever shell is up.
//   STOP          top-right of every screen while the AI thinks, acts or waits: an error-coloured
//                 pill that squares up under the finger. A click runs `screenpilot stop` as a
//                 process, so it works even if the daemon is stuck
//   status        under the word: thinking / acting / paused / halted, with a breathing dot
//   confirm box   Yes / No, unfolding out of the STOP pill when an action needs your OK
//   answer card   how the last run ended, unfolding out of the same spot (click to dismiss)
//   AI cursor     shared mode: the theme's tertiary arrow with an AI chip; where it lands, a ring
//                 blooms: the spot the AI is about to act on
//   prompt        an M3 search bar (`screenpilot prompt ask|act`, the keybinds)
// Colours are the shells' own M3 roles, read from the current matugen theme (quickTheme.qml) and
// followed live. Motion: spatial things on expressive springs, colour and opacity on short
// non-bouncy curves. The daemon paints over the rects reported here in every screenshot (and hides
// the AI cursor while it takes one), and refuses AI clicks inside them.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property string phase: "idle"
    property string reason: ""
    property string answer: ""
    property bool answerIsError: false
    property var confirmReq: null
    property string promptMode: ""
    property bool cursorShown: false
    property real cursorX: 0
    property real cursorY: 0
    property int glideMs: 300
    property bool haltFlash: false
    property string resumeKeys: ""   // the resume shortcut as bound, from the daemon
    // "CTRL + SHIFT + Escape" as a short label: "Ctrl ⇧ Esc"
    readonly property string resumeLabel: resumeKeys.replace(/SUPER/g, "Super").replace(/CTRL/g, "Ctrl")
        .replace(/SHIFT/g, "⇧").replace(/ALT/g, "Alt").replace(/Escape/g, "Esc").replace(/ \+ /g, " ")
    readonly property bool active: phase === "thinking" || phase === "acting" || phase === "paused"
    readonly property string cli: Quickshell.env("SCREENPILOT_CLI") || "screenpilot"

    readonly property int margin: 16
    readonly property int stopW: 176
    readonly property int stopH: 68
    readonly property int cardW: 360
    readonly property int confirmH: 132

    // ── the theme: the shells' M3 roles (defaults: a dark M3 baseline until the file is read) ──
    property var roles: ({})
    function role(name, fallback) { return roles[name] !== undefined ? roles[name] : fallback }
    readonly property color errorC: role("error", "#ffb4ab")
    readonly property color onErrorC: role("on_error", "#690005")
    readonly property color errorContainer: role("error_container", "#93000a")
    readonly property color onErrorContainer: role("on_error_container", "#ffdad6")
    readonly property color surfaceHigh: role("surface_container_high", "#2a292f")
    readonly property color surfaceHighest: role("surface_container_highest", "#35343a")
    readonly property color onSurface: role("on_surface", "#e4e1e9")
    readonly property color onSurfaceVariant: role("on_surface_variant", "#c6c5d0")
    readonly property color outlineVariant: role("outline_variant", "#46464f")
    readonly property color primary: role("primary", "#bac3ff")
    readonly property color onPrimary: role("on_primary", "#232c61")
    readonly property color secondaryContainer: role("secondary_container", "#434659")
    readonly property color onSecondaryContainer: role("on_secondary_container", "#dfe1f9")
    readonly property color tertiary: role("tertiary", "#e7b9d5")
    readonly property color onTertiary: role("on_tertiary", "#46263b")
    readonly property color tertiaryContainer: role("tertiary_container", "#5e3c52")
    readonly property color onTertiaryContainer: role("on_tertiary_container", "#ffd8ee")

    FileView {
        path: Quickshell.env("HOME") + "/.config/color-schemes/current/quickTheme.qml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const found = {}
            const re = /property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"/g
            let m
            while ((m = re.exec(text())) !== null) found[m[1]] = m[2]
            root.roles = found
        }
    }

    // motion: expressive spatial springs, quick effects
    component Spring: SpringAnimation { spring: 4.2; damping: 0.42; epsilon: 0.002 }
    component Effect: ColorAnimation { duration: 150; easing.type: Easing.OutCubic }

    function send(obj) {
        if (!sock.connected) return
        sock.write(JSON.stringify(obj) + "\n")
        sock.flush()
    }

    function handle(ev) {
        if (ev.resumeKeys) resumeKeys = ev.resumeKeys
        if (ev.type === "status" || ev.type === "state") {
            phase = ev.state
            reason = ev.reason || ""
            if (phase === "halted") {
                haltFlash = true
                haltTimer.restart()
                confirmReq = null
                cursorShown = false
                reportRects()
            }
            if (active) answer = ""
        } else if (ev.type === "cursor") {
            if (ev.hide) { cursorShown = false; return }
            glideMs = ev.ms || 0
            cursorX = ev.x
            cursorY = ev.y
            cursorShown = true
        } else if (ev.type === "confirm") {
            confirmReq = ev
            reportRects()
        } else if (ev.type === "confirmed") {  // answered, or timed out (no answer is no)
            if (confirmReq && confirmReq.id === ev.id) { confirmReq = null; reportRects() }
        } else if (ev.type === "prompt") {
            promptMode = ev.mode
        } else if (ev.type === "answer" || ev.type === "error") {
            if (phase === "halted") { haltFlash = true; haltTimer.restart() }  // asked while stopped: show the way back
            answer = ev.text || ""
            answerIsError = ev.type === "error"
            answerTimer.restart()
        }
    }

    // where the AI may never click, in layout coordinates: STOP, and the confirm box while it shows
    function reportRects() {
        const rects = []
        for (const s of Quickshell.screens) {
            const w = confirmReq ? cardW : stopW
            const h = stopH + (confirmReq ? 8 + confirmH : 0)
            rects.push([s.x + s.width - margin - w, s.y + margin, w, h])
        }
        send({ cmd: "overlay", rects: rects })
    }

    function answerConfirm(yes) {
        if (!confirmReq) return
        send({ cmd: "confirm", id: confirmReq.id, yes: yes })
        confirmReq = null
        reportRects()
    }

    Socket {
        id: sock
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "") + "/screenpilot.sock"
        connected: true
        onConnectedChanged: if (connected) { root.send({ cmd: "subscribe" }); root.reportRects() }
        parser: SplitParser { onRead: line => { try { root.handle(JSON.parse(line)) } catch (e) {} } }
    }
    // the daemon restarts, or isn't listening yet: try again every second
    Timer { interval: 1000; repeat: true; running: !sock.connected; onTriggered: sock.connected = true }
    Connections { target: Quickshell; function onScreensChanged() { root.reportRects() } }

    Timer { id: haltTimer; interval: 8000; onTriggered: root.haltFlash = false }
    Timer { id: answerTimer; interval: 15000; onTriggered: root.answer = "" }

    // an M3 button: pill at rest, squares up while pressed, a state layer on hover and press
    component M3Button: Rectangle {
        id: btn
        property string label
        property color fill
        property color ink
        signal clicked
        implicitWidth: Math.max(96, lbl.implicitWidth + 40)
        implicitHeight: 44
        radius: area.pressed ? 12 : height / 2
        color: fill
        Behavior on radius { Spring {} }
        scale: area.pressed ? 0.96 : 1
        Behavior on scale { Spring {} }
        Rectangle {  // state layer
            anchors.fill: parent
            radius: parent.radius
            color: btn.ink
            opacity: area.pressed ? 0.12 : area.containsMouse ? 0.08 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Text { id: lbl; anchors.centerIn: parent; text: btn.label; color: btn.ink; font.pixelSize: 15; font.weight: Font.DemiBold }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }

    // ── STOP, status, confirm, answer: top-right of each screen, all out of one spot ──
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: corner
            required property var modelData
            screen: modelData
            readonly property bool shown: root.active || root.haltFlash || root.confirmReq !== null || root.answer !== ""
            visible: shown || stopPill.scale > 0.02
            anchors { top: true; right: true }
            margins { top: root.margin; right: root.margin }
            implicitWidth: root.cardW
            implicitHeight: Math.max(1, column.implicitHeight + 24)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "screenpilot-stop"
            mask: Region { item: column }

            Column {
                id: column
                anchors.right: parent.right
                spacing: 8

                Rectangle {
                    id: stopPill
                    anchors.right: parent.right
                    readonly property bool live: root.active || root.haltFlash
                    visible: scale > 0.02
                    width: root.stopW
                    height: root.stopH
                    // a pill that squares up under the finger (M3E: shape answers the press)
                    radius: stopArea.pressed ? 18 : height / 2
                    Behavior on radius { Spring {} }
                    color: root.active ? root.errorC : root.surfaceHighest
                    Behavior on color { Effect {} }
                    transformOrigin: Item.TopRight
                    // springs in from the corner, never pops
                    scale: !live ? 0 : stopArea.pressed ? 0.94 : 1
                    Behavior on scale { Spring {} }

                    Rectangle {  // state layer
                        anchors.fill: parent
                        radius: parent.radius
                        color: root.active ? root.onErrorC : root.onSurface
                        opacity: stopArea.pressed ? 0.12 : stopArea.containsMouse ? 0.08 : 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 12
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.active ? "stop_circle" : "play_circle"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 30
                            color: root.active ? root.onErrorC : root.onSurface
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: root.active ? "STOP" : "Resume"
                                color: root.active ? root.onErrorC : root.onSurface
                                font.pixelSize: 21
                                font.weight: Font.Black
                                font.letterSpacing: root.active ? 1.5 : 0
                            }
                            Row {
                                spacing: 6
                                Rectangle {  // breathing while it thinks; still otherwise
                                    id: dot
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6; height: 6; radius: 3
                                    color: root.active ? root.onErrorC : root.onSurfaceVariant
                                    SequentialAnimation on opacity {
                                        running: root.phase === "thinking"
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) dot.opacity = 1
                                        NumberAnimation { to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
                                    }
                                }
                                Text {
                                    text: root.phase === "paused" ? "you have it" : root.active ? root.phase
                                        : "stopped" + (root.resumeLabel ? " · " + root.resumeLabel : "")
                                    color: root.active ? root.onErrorC : root.onSurfaceVariant
                                    opacity: 0.85
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                    MouseArea {
                        id: stopArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.active || root.phase === "halted"
                        cursorShape: Qt.PointingHandCursor
                        // its own process either way, so it works even if the daemon is stuck
                        onClicked: Quickshell.execDetached([root.cli, root.active ? "stop" : "resume"])
                    }
                }

                // the confirm box unfolds out of the STOP pill
                Rectangle {
                    id: confirmCard
                    anchors.right: parent.right
                    readonly property bool open: root.confirmReq !== null
                    visible: open || opacity > 0.01
                    width: root.cardW
                    height: root.confirmH
                    radius: 28
                    color: root.surfaceHigh
                    border.width: 1
                    border.color: root.outlineVariant
                    transformOrigin: Item.TopRight
                    scale: open ? 1 : 0.4
                    opacity: open ? 1 : 0
                    Behavior on scale { Spring {} }
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Text {
                        x: 22; y: 18
                        width: parent.width - 44
                        text: root.confirmReq ? root.confirmReq.question : ""
                        color: root.onSurface
                        font.pixelSize: 15
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                    Row {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
                        spacing: 8
                        M3Button { label: "No"; fill: root.secondaryContainer; ink: root.onSecondaryContainer; onClicked: root.answerConfirm(false) }
                        M3Button { label: "Yes"; fill: root.primary; ink: root.onPrimary; onClicked: root.answerConfirm(true) }
                    }
                }

                // how the run ended, out of the same spot
                Rectangle {
                    anchors.right: parent.right
                    readonly property bool open: root.answer !== "" && !root.active
                    visible: open || opacity > 0.01
                    width: root.cardW
                    height: answerText.implicitHeight + 40
                    radius: 28
                    color: root.answerIsError ? root.errorContainer : root.surfaceHigh
                    border.width: root.answerIsError ? 0 : 1
                    border.color: root.outlineVariant
                    transformOrigin: Item.TopRight
                    scale: open ? 1 : 0.4
                    opacity: open ? 1 : 0
                    Behavior on scale { Spring {} }
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Text {
                        id: answerText
                        x: 22; y: 20
                        width: parent.width - 44
                        text: root.answer
                        color: root.answerIsError ? root.onErrorContainer : root.onSurface
                        font.pixelSize: 15
                        lineHeight: 1.15
                        wrapMode: Text.Wrap
                        maximumLineCount: 12
                        elide: Text.ElideRight
                    }
                    MouseArea { anchors.fill: parent; onClicked: root.answer = "" }
                }
            }
        }
    }

    // ── the AI's own cursor (shared mode): click-through, over everything ──
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: cursorWin
            required property var modelData
            screen: modelData
            visible: root.cursorShown
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "screenpilot-cursor"
            mask: Region {}

            Item {
                id: aiCursor
                // the arrow's tip is at (2, 2)
                x: root.cursorX - cursorWin.modelData.x - 2
                y: root.cursorY - cursorWin.modelData.y - 2
                Behavior on x { NumberAnimation { duration: root.glideMs; easing.type: Easing.OutBack; easing.overshoot: 0.6 } }
                Behavior on y { NumberAnimation { duration: root.glideMs; easing.type: Easing.OutBack; easing.overshoot: 0.6 } }
                onXChanged: landing.restart()

                // where it lands, a ring blooms: the spot the AI is about to act on
                Rectangle {
                    id: ring
                    x: 2 - width / 2; y: 2 - height / 2
                    width: 44; height: 44; radius: 22
                    color: "transparent"
                    border.width: 2
                    border.color: root.tertiary
                    scale: 0; opacity: 0
                }
                SequentialAnimation {
                    id: landing
                    PauseAnimation { duration: Math.max(0, root.glideMs - 60) }
                    ParallelAnimation {
                        NumberAnimation { target: ring; property: "scale"; from: 0.3; to: 1; duration: 420; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ring; property: "opacity"; from: 0.9; to: 0; duration: 420; easing.type: Easing.InCubic }
                    }
                }

                Canvas {
                    id: arrow
                    width: 28; height: 34
                    property color fill: root.tertiary
                    property color edge: root.onTertiary
                    onFillChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d")
                        c.reset()
                        c.beginPath()
                        c.moveTo(2, 2); c.lineTo(2, 27); c.lineTo(8.5, 21); c.lineTo(13, 31)
                        c.lineTo(18, 29); c.lineTo(13.5, 19); c.lineTo(23, 19); c.closePath()
                        c.lineJoin = "round"
                        c.fillStyle = fill
                        c.fill()
                        c.lineWidth = 2
                        c.strokeStyle = edge
                        c.stroke()
                    }
                }
                Rectangle {
                    x: 20; y: 24
                    width: aiLabel.implicitWidth + 14
                    height: 20
                    radius: 10
                    color: root.tertiaryContainer
                    Text { id: aiLabel; anchors.centerIn: parent; text: "AI"; color: root.onTertiaryContainer; font.weight: Font.Black; font.pixelSize: 11 }
                }
            }
        }
    }

    // ── the prompt the keybinds open: an M3 search bar ──
    PanelWindow {
        id: promptWin
        readonly property bool open: root.promptMode !== ""
        visible: open || bar.opacity > 0.01
        anchors.top: true
        margins.top: 120
        implicitWidth: 680
        implicitHeight: 100
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "screenpilot-prompt"
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        onOpenChanged: if (open) promptInput.forceActiveFocus()

        Rectangle {
            id: bar
            readonly property bool act: root.promptMode === "act"
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: 640
            height: 64
            radius: 32
            color: root.surfaceHigh
            border.width: 2
            border.color: act ? root.tertiary : root.primary
            Behavior on border.color { Effect {} }
            transformOrigin: Item.Top
            scale: promptWin.open ? 1 : 0.85
            opacity: promptWin.open ? 1 : 0
            Behavior on scale { Spring {} }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Rectangle {  // the mode, as a container chip: Ask or Do
                id: chip
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                width: chipRow.implicitWidth + 24
                height: 44
                radius: 22
                color: bar.act ? root.tertiaryContainer : root.secondaryContainer
                Behavior on color { Effect {} }
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.act ? "touch_app" : "visibility"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: bar.act ? root.onTertiaryContainer : root.onSecondaryContainer
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.act ? "Do" : "Ask"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: bar.act ? root.onTertiaryContainer : root.onSecondaryContainer
                    }
                }
            }
            TextInput {
                id: promptInput
                anchors { left: chip.right; leftMargin: 14; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
                color: root.onSurface
                selectionColor: root.primary
                selectedTextColor: root.onPrimary
                font.pixelSize: 18
                clip: true
                onAccepted: {
                    const words = text.trim()
                    if (words) Quickshell.execDetached([root.cli, root.promptMode, words])
                    text = ""
                    root.promptMode = ""
                }
                Keys.onEscapePressed: { text = ""; root.promptMode = "" }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !promptInput.text
                    text: bar.act ? "What should the AI do?" : "Ask about what's on screen"
                    color: root.onSurfaceVariant
                    font.pixelSize: 18
                }
            }
        }
    }
}
