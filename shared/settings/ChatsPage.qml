import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// The chats with the shells' AI (scripts/parts/ask.py keeps each as a file): click one and the next
// question goes on with it; delete one, or all. Deleting takes two clicks, as ending a task does.
Page {
    id: page
    signal failed(string text)
    signal said(string text)
    readonly property string script: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "") + "/scripts/dotfiles"
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    property var chats: []
    property bool read: false
    property string asking: ""      // the chat (or "all") whose delete was clicked once
    Timer { id: stopAsking; interval: 4000; onTriggered: page.asking = "" }

    Process {
        id: reader
        running: true
        command: [page.script, "ask", "--chats"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // (the same list again would make every row anew, and lose the keyboard's place)
                    const got = JSON.parse(text)
                    if (JSON.stringify(got) !== JSON.stringify(page.chats)) page.chats = got
                } catch (e) {}
                page.read = true
            }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; onTriggered: reader.running = true }
    property string done: ""
    Process {
        id: writer
        stderr: StdioCollector { id: err }
        onExited: code => { code === 0 ? page.said(page.done) : page.failed(err.text.trim() || "That didn't take"); reader.running = true }
    }
    function run(args, words) {
        if (dry) { console.info("settings (dry): ask --chats " + args.join(" ")); return }
        if (writer.running) return
        done = words
        writer.exec([script, "ask", "--chats"].concat(args))
    }
    function ask(id) { asking = id; stopAsking.restart() }
    function remove(id) { asking = ""; run(["delete", id], id === "all" ? "All chats deleted" : "Chat deleted") }

    note: "The AI remembers what you said in a chat. Half an hour without a question, or asking for a “new chat”, begins the next one. Click a chat to go on with it."

    RowLayout {
        visible: page.chats.length > 0
        Layout.fillWidth: true
        Heading { Layout.fillWidth: true; text: "Chats" }
        Button {
            variant: page.asking === "all" ? "filled" : "outlined"
            icon: "delete"
            text: page.asking === "all" ? "Yes, delete all" : "Delete all"
            onClicked: page.asking === "all" ? page.remove("all") : page.ask("all")
        }
    }
    Txt {
        visible: page.read && page.chats.length === 0
        Layout.leftMargin: 16
        Layout.topMargin: 16
        role: "bodyMedium"
        text: "No chats yet. Super + A asks the AI."
        color: Colors.on_surface_variant
    }
    Repeater {
        model: page.chats
        ListRow {
            required property var modelData
            icon: "forum"
            label: modelData.title
            help: Qt.formatDateTime(new Date(modelData.when), "ddd d MMM, HH:mm") + "   ·   " + modelData.questions + (modelData.questions === 1 ? " question" : " questions")
            clickable: true
            onClicked: page.run(["use", modelData.id], "The next question goes on with this chat")
            IconButton {
                visible: page.asking !== modelData.id
                icon: "delete"; tip: "Delete"
                onClicked: page.ask(modelData.id)
            }
            Button {
                visible: page.asking === modelData.id
                variant: "text"
                text: "Delete it"
                onClicked: page.remove(modelData.id)
            }
        }
    }
}
