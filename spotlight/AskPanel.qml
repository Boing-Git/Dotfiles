import QtQuick

// The AI, in the search field's place: a field to ask in, and under it what you could ask, what it's doing,
// what it says, or the question it asks before something that can't be undone.
Item {
    id: panel
    property alias text: input.text
    readonly property bool typing: input.activeFocus
    // how high all of it is
    readonly property real high: fresh ? field.height + 12 + starts.implicitHeight : field.height + 14 + said.implicitHeight + 6
    // keys that aren't for the field (up, down, Tab, Esc) go to the bar
    property var bar: null
    function take(text) { if (text !== undefined) { input.text = text; input.cursorPosition = text.length } input.forceActiveFocus() }
    function send() { if (Asker.ask(input.text)) input.text = "" }

    readonly property bool fresh: !Asker.busy && Asker.answer === "" && !Asker.confirm && Asker.steps.length === 0
    readonly property var ideas: [["fit_screen", "Make the gaps between windows bigger"], ["palette", "Give me a theme in warm colours"], ["rocket_launch", "Open Steam on workspace 4"]]

    Rectangle {
        id: field
        width: parent.width
        height: 52
        radius: 26
        color: Colors.surface_container_highest
        SymbolIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "auto_awesome"; size: 22; filled: true; color: Colors.primary }
        TextInput {
            id: input
            anchors { left: parent.left; leftMargin: 50; right: go.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            clip: true
            font.family: Shared.textFont
            font.pixelSize: 16
            font.weight: 500
            color: Colors.on_surface
            selectionColor: Colors.primary
            selectedTextColor: Colors.on_primary
            onAccepted: panel.send()
            Keys.onPressed: event => { if ([Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Escape].indexOf(event.key) >= 0) { panel.bar.handles(event); event.accepted = true } }
            SmoothText { visible: input.text === ""; anchors.verticalCenter: parent.verticalCenter; text: Asker.busy ? "On it…" : Asker.waking ? "Waking up…" : "Ask for a change, or how something works"; width: input.width; elide: Text.ElideRight; font: input.font; color: Colors.on_surface_variant }
        }
        SmallButton { id: go; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; filled: input.text !== ""; enabled: input.text !== "" && !Asker.busy; icon: "arrow_upward"; label: "Ask"; onClicked: panel.send() }
    }

    // ── what you could ask ──
    Column {
        id: starts
        anchors { top: field.bottom; topMargin: 12; left: parent.left; right: parent.right }
        spacing: 2
        visible: panel.fresh
        Repeater {
            model: panel.ideas
            Rectangle {
                id: idea
                required property var modelData
                required property int index
                width: parent.width
                height: 48
                readonly property real a: hit.pressed ? 24 : index === 0 ? 24 : 4
                readonly property real b: hit.pressed ? 24 : index === panel.ideas.length - 1 ? 24 : 4
                topLeftRadius: a; topRightRadius: a; bottomLeftRadius: b; bottomRightRadius: b
                color: Colors.surface_container_highest
                Rectangle { anchors.fill: parent; topLeftRadius: idea.a; topRightRadius: idea.a; bottomLeftRadius: idea.b; bottomRightRadius: idea.b; color: Colors.on_surface; opacity: hit.pressed ? 0.12 : hit.containsMouse ? 0.08 : 0 }
                SymbolIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: idea.modelData[0]; size: 20; color: Colors.on_surface_variant }
                SmoothText { x: 50; width: parent.width - 66; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: idea.modelData[1]; font.pixelSize: 14; font.weight: 600; color: Colors.on_surface }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); panel.take(idea.modelData[1]) } }
            }
        }
    }

    // ── what it does and says ──
    Flickable {
        anchors { top: field.bottom; topMargin: 14; left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; bottom: parent.bottom }
        visible: !panel.fresh
        clip: true
        contentHeight: said.implicitHeight
        contentY: Math.max(0, contentHeight - height)
        Column {
            id: said
            width: parent.width
            spacing: 8
            SmoothText { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Asker.question; font.pixelSize: 12; font.weight: 700; color: Colors.on_surface_variant }
            Repeater {
                model: Asker.steps
                Row {
                    required property var modelData
                    spacing: 8
                    SymbolIcon { text: modelData.ok ? "check" : "error"; size: 18; color: modelData.ok ? Colors.primary : Colors.error }
                    SmoothText { width: said.width - 26; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: modelData.text; font.pixelSize: 14; color: Colors.on_surface_variant }
                }
            }
            SmoothText { visible: Asker.busy && Asker.answer === ""; text: Asker.steps.length ? "Still at it…" : "Thinking…"; font.pixelSize: 16; font.weight: 500; color: Colors.on_surface }
            SmoothText { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: Asker.answer; font.pixelSize: 16; font.weight: 500; color: Asker.ok ? Colors.on_surface : Colors.error }
            // (the keys start on Cancel: an Enter too many restarts nothing)
            Column {
                visible: !!Asker.confirm
                spacing: 12
                width: parent.width
                SmoothText { width: parent.width; wrapMode: Text.Wrap; text: Asker.confirm ? Asker.confirm.question : ""; font.pixelSize: 16; font.weight: 700; color: Colors.on_surface }
                Row {
                    spacing: 8
                    Repeater {
                        model: Asker.confirm ? [{ t: "Cancel", yes: false }, { t: Asker.confirm.yes || "Yes", yes: true }] : []
                        Rectangle {
                            id: choice
                            required property var modelData
                            width: word.implicitWidth + 36
                            height: 40
                            radius: press.pressed ? 10 : 20
                            Behavior on radius { Move { ease: Ease.corners } }
                            color: modelData.yes ? Colors.error_container : Colors.secondary_container
                            border.width: activeFocus ? 3 : 0
                            border.color: Colors.secondary
                            activeFocusOnTab: true
                            function pick() { Sounds.play("tap"); Asker.say(modelData.yes); panel.take() }
                            Component.onCompleted: if (!modelData.yes) forceActiveFocus()
                            Keys.onReturnPressed: pick()
                            Keys.onEnterPressed: pick()
                            Keys.onSpacePressed: pick()
                            Keys.onEscapePressed: { Asker.say(false); panel.take() }
                            Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus()
                            Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus()
                            SmoothText { id: word; anchors.centerIn: parent; text: choice.modelData.t; font.pixelSize: 14; font.weight: 700; color: choice.modelData.yes ? Colors.on_error_container : Colors.on_secondary_container }
                            MouseArea { id: press; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: choice.pick() }
                        }
                    }
                }
            }
        }
    }
}
