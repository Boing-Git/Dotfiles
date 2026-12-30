import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// About: the dotfiles' shells as their mascots, side by side on a card, in every shell that has one. The shell
// that runs (`here`) is the one picked; a click, or Tab and the arrows and Enter, picks another to read its line.
// They all watch the pointer. Escape or a click outside closes it. (Changing shell is Settings → All shells → Shell.)
// Each mascot keeps a secret (the spoilers section at the end of quickshell/CLAUDE.md).
//
//   About { here: "droplet"; roles: Colors; screen: … }      open(), or: qs ipc call about open
//
// `glass`: the shell's own liquid glass, as an item over the whole window, under the card (`card`, `dim`); while its
// `on` is true the card leaves its own colour out.
PanelWindow {
    id: win

    required property string here
    // the shell's M3 colours (Dial-E's Roles, Droplet's Colors: matugen's names)
    required property var roles
    property Component glass: null
    readonly property alias card: card
    readonly property real dim: 0.45 * scrim.opacity

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: shown || scrim.opacity > 0.01
    WlrLayershell.namespace: "dotfiles-about"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region {
        width: win.shown ? win.width : 0
        height: win.shown ? win.height : 0
    }

    property bool shown: false
    function open() {
        story = ""
        picked = here
        taps = 0
        shown = true
    }
    function close() { shown = false }
    onShownChanged: Sounds.play(shown ? "open" : "close")
    IpcHandler {
        target: "about"
        function open(): void { win.open() }
        function close(): void { win.close() }
    }

    // ── the shells ── each with its colours, its line and its secret's words
    readonly property var shells: [
        { name: "dial-e", title: "Dial-E", tone: "primary",
          line: "Dials that sleep in the corners and wake when you come close.",
          story: "Hi, I'm Dial-E! I'm round because everything here is: your tools are dials in the corners and on the edges, and they spin. Try flicking a ring, pulling an app off the launcher onto a workspace, or turning a knob with your hand further out for finer steps." },
        { name: "puffy", title: "Puffy", tone: "tertiary",
          line: "A pill, and panels that grow out of it: everything in reach.",
          story: "Puff! I'm Puffy, the shell OmniFormis started as. I puff up when you open things and calm down when you close them. Try my control center's quick toggles, the launcher's /run and the overview." },
        { name: "droplet", title: "Droplet", tone: "secondary",
          line: "Pull a drop out of the edge and drag it onto the next.",
          story: "Blup. I'm Droplet. In my shell you pull a drop out of the edge and drag it onto circles, and the chain joins like water: Apps onto an app, Wi-Fi onto a network. A click on a circle does it too." },
        { name: "spotlight", title: "Spotlight", tone: "primary",
          line: "One bar in three pieces: type a thing, or scroll to it.",
          story: "Wheee! I'm Spotlight, and I'm three pieces because my bar is. We always go one after the other. Type anything and I roll to it, scroll and I go through it all, and my first piece turns into whatever you need: a slider, a switch, a list." }
    ]
    readonly property var shell: shells.find(s => s.name === picked) || shells[0]

    property string picked: here    // whose line is read
    property string story: ""       // a secret found: its words
    property int taps: 0            // on Dial-E
    Timer { id: tapWindow; interval: 3000; onTriggered: win.taps = 0 }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    }

    // the pointer, for the eyes; a click outside the card closes
    property point pointer: Qt.point(width / 2, height / 2)
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: mouse => win.pointer = Qt.point(mouse.x, mouse.y)
        onClicked: win.close()
    }
    Shortcut { sequence: "Escape"; enabled: win.shown; onActivated: win.close() }
    Shortcut { sequence: "Right"; enabled: win.shown; onActivated: keys.step(true) }
    Shortcut { sequence: "Left"; enabled: win.shown; onActivated: keys.step(false) }

    // it holds the keys until they go to a mascot, so no ring shows when the mouse opened it
    Item {
        id: keys
        focus: win.shown
        function step(on) { (Window.activeFocusItem || keys).nextItemInFocusChain(on).forceActiveFocus() }
    }

    Loader { id: pane; anchors.fill: parent; active: win.visible; sourceComponent: win.glass }

    Rectangle {
        id: card
        width: 880
        height: 440
        anchors.centerIn: parent
        radius: 32                  // M3E extra large increased
        color: pane.item && pane.item.on ? "transparent" : win.roles.surface_container
        // (what it says comes once it is there, and is gone before it goes)
        property real held: win.shown && scale > 0.995 ? 1 : 0
        ContentFade on held {}
        opacity: win.shown || held > 0.02 ? 1 : 0
        scale: win.shown || held > 0.02 ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        Behavior on scale { enabled: !Shared.reduceMotion; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] } }

        // (a click on the card stays on the card)
        MouseArea { anchors.fill: parent }

        SmoothText {
            x: 36
            y: 28
            text: "Your shells"
            opacity: card.held
            font.pixelSize: 14
            font.weight: 700
            color: win.roles.on_surface_variant
        }

        Row {
            opacity: card.held
            anchors.horizontalCenter: parent.horizontalCenter
            y: 62
            spacing: 8

            Repeater {
                model: win.shells
                Item {
                    id: slot
                    required property var modelData
                    readonly property string name: modelData.name
                    readonly property bool runs: name === win.here
                    readonly property bool picked: name === win.picked
                    width: 200
                    height: 250

                    activeFocusOnTab: true
                    Keys.onSpacePressed: click()
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.title + (runs ? ", running" : "")
                    Accessible.onPressAction: click()
                    FocusRing { corner: 28; border.color: win.roles.secondary }

                    // a poke, and its line is read (seven for Dial-E: its secret)
                    function click() {
                        Sounds.play("tap")
                        mascot.poke()
                        win.picked = name
                        win.story = ""
                        if (name !== "dial-e") return
                        win.taps++
                        tapWindow.restart()
                        if (win.taps >= 7) { win.taps = 0; tell() }
                    }
                    function tell() { win.picked = name; mascot.cheer(); win.story = modelData.story }

                    // the picked one full size, the others smaller, on a spring
                    SpringValue {
                        id: grow
                        to: slot.picked ? 1 : 0.8
                        stiffness: 800
                        dampingRatio: 0.6
                        epsilon: 0.001
                        Component.onCompleted: snap(to)
                    }

                    Mascot {
                        id: mascot
                        kind: slot.name
                        width: 170
                        height: 170
                        anchors.horizontalCenter: parent.horizontalCenter
                        scale: grow.value
                        body: win.roles[slot.modelData.tone + "_container"]
                        ink: win.roles["on_" + slot.modelData.tone + "_container"]
                        accent: win.roles[slot.modelData.tone]
                        eyeWhite: win.roles.primary_fixed
                        pupil: win.roles.on_primary_fixed

                        // it looks at the pointer
                        look: {
                            const p = mapFromItem(null, win.pointer.x, win.pointer.y)
                            return Qt.point(Math.max(-1, Math.min(1, (p.x - width / 2) / 260)), Math.max(-1, Math.min(1, (p.y - height / 2) / 260)))
                        }
                    }

                    SmoothText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 182
                        text: slot.modelData.title
                        font.pixelSize: 22
                        font.weight: 800
                        color: slot.picked ? win.roles.primary : win.roles.on_surface
                    }
                    SmoothText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 212
                        text: slot.runs ? "running" : ""
                        font.pixelSize: 12
                        font.weight: 600
                        color: win.roles.on_surface_variant
                    }

                    // hold Puffy until it's fully puffed, pull Droplet down to pour it, or scroll Spotlight round: its secret
                    MouseArea {
                        anchors.fill: mascot
                        property real pressedAt: 0
                        property point from: Qt.point(0, 0)
                        property bool secret: false

                        // (three notches of the wheel, or as far on a touchpad)
                        property real rolled: 0
                        onWheel: wheel => {
                            if (slot.name !== "spotlight") return
                            const before = Math.floor(rolled / 120)
                            rolled += Math.abs(wheel.angleDelta.y)
                            if (Math.floor(rolled / 120) > before) mascot.poke()   // (a touchpad sends many small ones)
                            if (rolled >= 360) { rolled = 0; slot.tell() }
                        }
                        onPressed: mouse => {
                            pressedAt = Date.now()
                            from = Qt.point(mouse.x, mouse.y)
                            secret = false
                            if (slot.name === "puffy") { mascot.puffTo(1.2); holdTimer.restart() }
                        }
                        onPositionChanged: mouse => {
                            if (slot.name === "droplet" && pressed && !secret && mouse.y - from.y > 90) { secret = true; slot.tell() }
                        }
                        onReleased: mouse => {
                            holdTimer.stop()
                            mascot.puffTo(0)
                            if (secret || Date.now() - pressedAt > 450 || Math.hypot(mouse.x - from.x, mouse.y - from.y) > 12) return
                            slot.click()
                        }
                        Timer { id: holdTimer; interval: 1400; onTriggered: { parent.secret = true; slot.tell() } }
                    }
                }
            }
        }

        // the picked one's line, or a secret's words
        SmoothText {
            opacity: card.held
            anchors.horizontalCenter: parent.horizontalCenter
            y: 330
            width: card.width - 96
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: win.story || win.shell.line
            font.pixelSize: win.story !== "" ? 14 : 16
            font.weight: win.story !== "" ? 500 : 600
            color: win.roles.on_surface
        }
    }
}
