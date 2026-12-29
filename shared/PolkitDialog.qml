import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Wayland

// The administrator's password, asked for when an app needs it (polkit), the same in every shell: a card in the
// middle of the screen that says who asks and for what. Enter answers; Escape, Cancel or a click outside says no.
// While the shell runs it is the session's polkit agent: without one such a request fails without a word.
//
//   PolkitDialog { roles: Colors; screen: … }
//
// `glass`: the shell's own liquid glass under the card, as About.qml has it.
PanelWindow {
    id: win

    // the shell's M3 colours (Dial-E's Roles, Puffy's Theme, Droplet's Colors: matugen's names)
    required property var roles
    property Component glass: null
    readonly property alias card: card
    readonly property real dim: 0.45 * scrim.opacity

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: shown || scrim.opacity > 0.01
    WlrLayershell.namespace: "dotfiles-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region {
        width: win.shown ? win.width : 0
        height: win.shown ? win.height : 0
    }

    // the session has one agent, and an agent asks to be it only once: while another shell still is (one is taking over
    // from the other), a new one is made and asks again, later each time
    LazyLoader { id: agent; active: true; PolkitAgent {} }
    Timer {
        property int tries: 0
        interval: Math.min(60000, 1000 * Math.pow(2, tries))
        running: !agent.item || !agent.item.isRegistered
        repeat: true
        onTriggered: { agent.active = !agent.active; if (agent.active) tries++ }
    }
    property var flow: agent.item ? agent.item.flow : null
    readonly property bool shown: !!flow && !flow.isCompleted
    onShownChanged: Sounds.play(shown ? "open" : "close")

    // (kept while the card leaves: the request is gone by then)
    property string message: ""
    property string action: ""
    property string trouble: ""
    property bool checking: false
    onFlowChanged: {
        field.text = ""
        trouble = ""
        checking = false
        if (!flow) return
        message = flow.message
        action = flow.actionId
        field.forceActiveFocus()
    }
    Connections {
        target: win.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() { win.wrong("That password isn't right") }
        function onIsResponseRequiredChanged() {
            if (!win.flow.isResponseRequired) return
            win.checking = false
            field.forceActiveFocus()
        }
        function onSupplementaryMessageChanged() {
            const said = win.flow.supplementaryMessage
            if (said && win.flow.supplementaryIsError) win.wrong(said)
            else if (said) win.trouble = said
        }
    }
    function wrong(why) {
        checking = false
        trouble = why
        field.text = ""
        field.forceActiveFocus()
        Sounds.play("wrong")
        if (!Shared.reduceMotion) shake.restart()
    }
    function answer() {
        if (!shown || checking || field.text === "") return
        trouble = ""
        checking = true
        const typed = field.text
        field.text = ""
        flow.submit(typed)
    }
    function cancel() { if (shown) flow.cancelAuthenticationRequest() }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    }
    MouseArea { anchors.fill: parent; onClicked: win.cancel() }
    Shortcut { sequence: "Escape"; enabled: win.shown; onActivated: win.cancel() }

    Loader { id: pane; anchors.fill: parent; active: win.visible; sourceComponent: win.glass }

    Rectangle {
        id: card
        width: 420
        height: body.implicitHeight + 48
        anchors.centerIn: parent
        radius: 28                  // M3's dialog
        color: pane.item && pane.item.on ? "transparent" : win.roles.surface_container_high
        // (what it says comes once it is there, and is gone before it goes)
        property real held: win.shown && scale > 0.995 ? 1 : 0
        ContentFade on held {}
        opacity: win.shown || held > 0.02 ? 1 : 0
        scale: win.shown || held > 0.02 ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        Behavior on scale { enabled: !Shared.reduceMotion; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] } }

        // (a click on the card stays on the card)
        MouseArea { anchors.fill: parent }

        Column {
            id: body
            x: 24
            y: 24
            width: parent.width - 48
            opacity: card.held
            spacing: 16

            SymbolIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "admin_panel_settings"
                size: 24
                color: win.roles.secondary
            }
            SmoothText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Administrator password"
                font.pixelSize: 24
                color: win.roles.on_surface
            }
            SmoothText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: win.message
                font.pixelSize: 14
                color: win.roles.on_surface_variant
            }

            Rectangle {
                id: box
                width: parent.width
                height: 56
                radius: 28
                color: win.roles.surface_container_highest
                border.width: field.activeFocus ? 2 : 0
                border.color: win.trouble !== "" ? win.roles.error : win.roles.primary
                transform: Translate { id: aside }
                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: aside; property: "x"; to: -12; duration: 50; easing.type: Easing.OutSine }
                    NumberAnimation { target: aside; property: "x"; to: 12; duration: 100; easing.type: Easing.InOutSine }
                    NumberAnimation { target: aside; property: "x"; to: -7; duration: 100; easing.type: Easing.InOutSine }
                    NumberAnimation { target: aside; property: "x"; to: 0; duration: 100; easing.type: Easing.OutSine }
                }
                SymbolIcon {
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "key"
                    size: 20
                    color: win.roles.on_surface_variant
                }
                SmoothText {
                    anchors.fill: field
                    verticalAlignment: Text.AlignVCenter
                    visible: field.text === ""
                    text: win.checking ? "Checking…" : (win.flow && win.flow.inputPrompt ? String(win.flow.inputPrompt).replace(/:\s*$/, "") : "Password")
                    font.pixelSize: 16
                    color: win.roles.on_surface_variant
                }
                SmoothInput {
                    id: field
                    anchors { fill: parent; leftMargin: 50; rightMargin: 18 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    focus: true
                    activeFocusOnTab: true
                    readOnly: win.checking
                    // (polkit says when an answer is no secret, e.g. a user's name)
                    echoMode: win.flow && win.flow.responseVisible ? TextInput.Normal : TextInput.Password
                    font.pixelSize: 16
                    color: win.roles.on_surface
                    selectionColor: win.roles.primary
                    selectedTextColor: win.roles.on_primary
                    Accessible.name: "Administrator password"
                    onAccepted: win.answer()
                }
            }
            SmoothText {
                width: parent.width
                leftPadding: 18
                wrapMode: Text.Wrap
                // what went wrong, else which permission it is
                text: win.trouble !== "" ? win.trouble : win.action
                font.pixelSize: 12
                color: win.trouble !== "" ? win.roles.error : win.roles.on_surface_variant
            }

            Row {
                anchors.right: parent.right
                spacing: 8
                Choice { label: "Cancel"; onUsed: win.cancel() }
                Choice { label: "Allow"; filled: true; enabled: field.text !== ""; onUsed: win.answer() }
            }
        }
    }

    component Choice: Rectangle {
        id: choice
        property string label
        property bool filled: false
        signal used()
        width: words.implicitWidth + 48
        height: 40
        radius: 20
        opacity: enabled ? 1 : 0.5
        color: filled ? win.roles.primary : "transparent"
        activeFocusOnTab: enabled
        Keys.onSpacePressed: used()
        Keys.onReturnPressed: used()
        Keys.onEnterPressed: used()
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: used()
        FocusRing { corner: 20; border.color: win.roles.secondary }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: words.color
            opacity: hit.pressed ? 0.1 : hit.containsMouse ? 0.08 : 0
        }
        SmoothText {
            id: words
            anchors.centerIn: parent
            text: choice.label
            font.pixelSize: 14
            font.weight: 600
            color: choice.filled ? win.roles.on_primary : win.roles.primary
        }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: choice.used() }
    }
}
