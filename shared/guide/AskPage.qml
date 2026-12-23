import QtQuick
import QtQuick.Layouts
import "settings"
import "facts.js" as Facts

// Ask: one search over the features, shortcuts, settings, commands and docs, as you type. Enter (or
// the first row) gives the question to the local AI with what the search found: it answers from
// that and nothing else, and shows which of it it used.
Page {
    id: page
    readonly property string q: app.query.trim()
    readonly property var found: app.find(q, 40)

    // ── the AI ──
    property var said: null             // { answer, used } once it has
    property string saidFor: ""         // the question it answered (new words hide the answer)
    property bool busy: false
    property int asked: 0
    readonly property bool shown: said !== null && saidFor === q
    Connections {
        target: app
        function onAsksChanged() { page.askAI() }
        function onFocusAsk() { bar.focusInput() }
        function onQueryChanged() { if (bar.text !== app.query) bar.text = app.query; page.toTop() }
    }
    property var given: []
    function askAI() {
        if (!app.canAsk || q === "" || (saidFor === q && (busy || shown))) return
        const n = ++asked
        given = app.find(q, 14)
        saidFor = q
        said = null
        busy = true
        app.call(["ask", q, JSON.stringify(given.map(Facts.fact))], (text, err) => {
            if (n !== page.asked) return            // a newer question is on its way
            page.busy = false
            let j
            try { j = JSON.parse(text) } catch (e) { j = { error: err || "The local AI gave no usable answer." } }
            if (j.error) { app.say(j.error, "error"); page.saidFor = ""; return }
            page.said = j
        })
    }
    Component.onCompleted: { bar.text = app.query; if (!app.railWide) bar.focusInput() }

    // with the rail narrow, its bar is here
    header: SearchBar {
        id: bar
        visible: !app.railWide
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        placeholder: "Search in Guide"
        onTextChanged: if (visible && text !== app.query) app.searchFor(text)
        onAccepted: { app.query = text; page.askAI() }
    }

    // ── nothing typed: what you could ask ──
    Txt {
        visible: page.q === ""
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyLarge"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Type what you're looking for, in your own words. " + (app.canAsk ? "Enter asks the local AI, which answers from what's here." : "")
    }
    Repeater {
        model: page.q === "" ? ["How do I stop windows bouncing?", "Take a screenshot of an area", "Change the wallpaper", "Where is the screen AI?", "Make the text bigger", "What does low-spec mode do?"] : []
        ListRow {
            required property string modelData
            icon: "help"
            label: modelData
            clickable: true
            onClicked: app.askFor(modelData)
        }
    }

    // ── the AI's row, its answer and what it came from ──
    ListRow {
        id: aiRow
        visible: page.q !== "" && app.canAsk && !page.shown
        icon: "auto_awesome"
        label: page.busy ? "Asking the local AI…" : "Ask the local AI"
        help: page.busy ? "A few seconds." : "“" + page.q + "”, answered from what Guide knows"
        clickable: !page.busy
        onClicked: page.askAI()
        Layout.topMargin: page.busy ? 12 : 0
        Layout.bottomMargin: page.busy ? 12 : 0
        AiGlow { id: rowGlow; parent: aiRow; anchors.fill: parent; z: -1; radius: Look.cornerLarge; thinking: page.busy; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
        behind: AiGlow { of: rowGlow; anchors.fill: parent; radius: Look.cornerLarge }
    }
    Rectangle {
        visible: page.shown
        onVisibleChanged: if (visible) answerGlow.greet()
        AiGlow { id: answerGlow; anchors.fill: parent; z: -1; radius: parent.radius; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
        Layout.topMargin: 12
        Layout.bottomMargin: 12
        Layout.fillWidth: true
        implicitHeight: answer.implicitHeight + 48
        radius: Look.cornerExtraLarge
        color: Colors.surface_container_high
        AiGlow { of: answerGlow; strength: 0.4; anchors.fill: parent; radius: parent.radius }
        ColumnLayout {
            id: answer
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 16
            Txt { Layout.fillWidth: true; role: "bodyLarge"; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: page.shown ? page.said.answer : "" }
            Flow {
                visible: page.shown && page.said.used.length > 0
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: page.shown ? page.said.used.map(i => page.given[i]) : []
                    Chip { required property var modelData; icon: modelData.icon; text: modelData.title; onClicked: app.open(modelData.go) }
                }
            }
        }
    }

    // ── what the search found ──
    Heading { visible: page.q !== ""; text: page.found.length ? "In these dotfiles" : "Nothing here matches “" + page.q + "”" }
    Repeater {
        model: page.found
        ListRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.title
            help: modelData.sub + (modelData.text && modelData.kind !== "key" ? "\n" + modelData.text : "")
            clickable: true
            onClicked: app.open(modelData.go)
            KeyChips { visible: keys.length > 0; anchors.verticalCenter: parent.verticalCenter; keys: parent.parent.modelData.keys && parent.parent.modelData.keys.length ? parent.parent.modelData.keys[0].split(" + ") : [] }
        }
    }
}
