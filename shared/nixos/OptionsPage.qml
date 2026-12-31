import QtQuick
import QtQuick.Layouts
import "settings"

// Options: every option your config has, from its own docs (NixOS's modules, your modules, Home
// Manager's), searched by name and description. Open one to read its docs, see its value now and
// which of your files set it, and set it: a switch for yes/no, a choice for a fixed list, a
// field for words and numbers, a Nix value for the rest. The app writes it into its own file
// (hosts/<host>/nixos-app.nix) and checks the config still evaluates, or takes it back out.
Page {
    id: page
    note: open === "" ? "Every option your config can set, from the docs of what you have: NixOS, your own modules and Home Manager." : ""
    property var results: []
    property var mine: []
    property bool searching: false
    property string query: ""
    property string open: ""          // the option being read
    property var detail: null
    property bool reading: false
    property bool saving: false

    Component.onCompleted: { loadMine(); search(); take() }
    Connections { target: app; function onRevisionChanged() { page.loadMine(); if (page.open) page.read(page.open) } }
    Connections { target: app; function onSeedChanged() { page.take() } }
    // the sidebar's search sent you here: to one option, or to its words
    function take() {
        const s = app.seed
        if (!s || s.place !== "options") return
        app.seed = null
        if (s.option) page.read(s.option)
        else { page.open = ""; bar.text = s.query || "" }
    }
    function loadMine() { app.call(["options"], j => { if (!j.error) page.mine = j }) }

    Timer { id: wait; interval: 300; onTriggered: page.search() }
    property int asked: 0
    function search() {
        const q = page.query.trim()
        const n = ++asked
        if (q === "") { results = []; searching = false; return }
        searching = true
        app.call(["options", q], j => {
            if (n !== page.asked) return
            page.searching = false
            if (j.error) { app.say(j.error, "error"); page.results = [] } else page.results = j
        })
    }
    function read(name) {
        open = name
        reading = true
        app.call(["option", name], j => {
            if (page.open !== name) return
            page.reading = false
            if (j.error) { app.say(j.error, "error"); page.open = ""; return }
            page.detail = j
        })
    }
    function set(value, raw) {
        const name = page.open
        saving = true
        app.call(["set", name, value].concat(raw ? ["--nix"] : []), j => {
            page.saving = false
            if (j.error) { app.say("Not set: " + j.error, "error"); return }
            app.changed("set " + name)
            app.say("Set " + name + " = " + j.value + ". Rebuild to use it.", "ok")
            page.loadMine()
            page.read(name)
        })
    }
    function unset() {
        const name = page.open
        app.call(["unset", name], j => {
            if (j.error) { app.say(j.error, "error"); return }
            app.changed("reset " + name)
            app.say("Took the app's " + name + " out: your files decide it again.", "ok")
            page.loadMine()
            page.read(name)
        })
    }
    function firstLine(d) {
        let s = (d || "").split("\n\n")[0].replace(/\s+/g, " ")
        const dot = s.indexOf(". ")
        if (dot > 0) s = s.slice(0, dot + 1)
        return s.length > 160 ? s.slice(0, 157) + "…" : s
    }

    // ── the list ── (its search bar pinned over it)
    header: SearchBar {
        id: bar
        visible: page.open === ""
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        placeholder: "Search options, e.g. printing, bluetooth, firewall"
        onTextChanged: {
            page.query = text

            // (from the first letter: "No option matches" would show while it waits for the next one)
            page.searching = text.trim() !== ""
            wait.restart()
        }
    }
    Flow {
        visible: page.open === "" && page.query === ""
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        spacing: 8
        Repeater {
            model: ["printing", "bluetooth", "firewall", "steam", "git", "time zone", "swap", "auto upgrade"]
            Chip { required property string modelData; text: modelData; onClicked: bar.text = modelData }
        }
    }
    RowLayout {
        visible: page.open === "" && page.query === "" && page.mine.length > 0
        Layout.fillWidth: true
        Heading { text: "Set in this app  ·  " + page.mine.length }
        // every setting the app wrote comes out at once (asked first: type the phrase)
        Button {
            Layout.topMargin: 12
            variant: "text"
            icon: "clear_all"
            text: "Clear all"
            onClicked: app.ask = { title: "Clear all settings", verb: "Clear all", phrase: "clear all",
                body: "Takes out all " + page.mine.length + " settings this app wrote (hosts/<host>/nixos-app.nix). Your own files decide them again at the next rebuild.",
                run: () => app.call(["clear", "options"], j => {
                    if (j.error) { app.say(j.error, "error"); return }
                    app.changed("cleared " + j.unset.length + " settings")
                    app.say("Took out " + j.unset.length + " settings. Rebuild to go back to your files' values.", "ok")
                    app.revision++
                }) }
        }
    }
    Txt {
        visible: page.open === "" && page.query === "" && page.mine.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Nothing set here yet. Search above, open an option and set it: it goes into hosts/<host>/nixos-app.nix, one line each, so you can always see and undo what the app did."
    }
    Txt {
        visible: page.open === "" && page.query !== "" && page.results.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: page.searching ? "Searching… The first search reads your config's docs once (a few seconds)." : "No option matches."
    }
    Repeater {
        model: page.open !== "" ? [] : page.query === "" ? page.mine : page.results
        ListRow {
            id: row
            required property var modelData
            icon: modelData.scope === "home" ? "person" : "settings"
            label: modelData.name
            help: (modelData.mine ? "set here: " + modelData.mine + " · " : "") + page.firstLine(modelData.description)
            clickable: true
            onClicked: page.read(modelData.name)
            Chip { clickable: false; visible: row.modelData.scope === "home"; text: "Home Manager" }
            SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "chevron_right"; size: 24; color: Colors.on_surface_variant }
        }
    }

    // ── one option ──
    RowLayout {
        visible: page.open !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 4
        spacing: 8
        IconButton { icon: "arrow_back"; tip: "Back to the list"; onClicked: { page.open = ""; page.detail = null } }
        Txt { Layout.fillWidth: true; role: "titleMedium"; font.family: Look.mono; elide: Text.ElideMiddle; text: page.open }
    }
    Skeleton { visible: page.open !== "" && (page.reading || !page.detail); Layout.fillWidth: true; Layout.preferredHeight: 400 }
    ColumnLayout {
        id: one
        readonly property var d: page.detail
        visible: page.open !== "" && !page.reading && !!d
        Layout.fillWidth: true
        spacing: 2
        // the type without "null or": what the editor is
        readonly property string base: d ? d.type.replace(/^null or /, "") : ""
        readonly property var choices: {
            if (!base.startsWith("one of ")) return []
            const s = base.slice(7)
            const q = s.match(/"([^"]*)"/g)
            return q ? q.map(x => x.slice(1, -1)) : s.split(/,\s*/)
        }
        readonly property string kind: !d ? "" : base === "boolean" ? "bool" : choices.length ? "enum"
            : /integer|float|number/.test(base) ? "number" : /^(string|non-empty string|absolute path|path|string, not containing newlines)/.test(base) ? "text" : "nix"
        readonly property var value: d ? d.value : null

        Txt {
            Layout.fillWidth: true
            Layout.margins: 16
            role: "bodyLarge"
            wrapMode: Text.Wrap
            textFormat: Text.MarkdownText
            text: one.d ? one.d.description || "No description." : ""
            onLinkActivated: link => Qt.openUrlExternally(link)
        }

        Heading { text: "Set it" }
        ListRow {
            visible: !!one.d && !one.d.settable
            icon: "block"
            label: "Not here"
            help: one.d && one.d.readOnly ? "It's read-only: NixOS sets it." : "It needs a name of yours (a <name> in it): set it in your files."
        }
        ListRow {
            visible: one.kind === "bool" && one.d.settable
            icon: "toggle_on"
            label: one.value === true ? "On" : "Off"
            help: "Takes effect at the next build"
            Toggle { checked: one.value === true; enabled: !page.saving; onToggled: v => page.set(JSON.stringify(v), false) }
        }
        ListRow {
            visible: one.kind === "enum" && one.d.settable && one.choices.length <= 4
            icon: "list"
            label: "One of"
            ButtonGroup {
                model: one.choices.map(c => ({ id: c, label: c }))
                current: one.value === null ? "" : String(one.value)
                onPicked: id => page.set(JSON.stringify(id), false)
            }
        }
        ListRow {
            id: pickRow
            visible: one.kind === "enum" && one.d.settable && one.choices.length > 4
            icon: "list"
            label: "One of " + one.choices.length
            help: "now: " + (one.value === null ? "not set" : one.value)
            Button {
                variant: "tonal"
                text: one.value === null ? "Pick" : String(one.value)
                onClicked: page.menu.open(this, one.choices, one.choices, one.value, v => page.set(JSON.stringify(v), false))
            }
        }
        ListRow {
            visible: (one.kind === "number" || one.kind === "text" || one.kind === "nix") && one.d.settable
            icon: "edit"
            label: one.kind === "nix" ? "A Nix value" : one.kind === "number" ? "A number" : "Text"
            help: one.kind === "nix" ? "Written as it is, e.g. [ \"a\" \"b\" ] or { x = 1; }. The config is checked before it's kept." : "Takes effect at the next build"
            under: RowLayout {
                Layout.fillWidth: true
                spacing: 8
                TextField {
                    id: field
                    Layout.fillWidth: true
                    mono: one.kind !== "text"
                    label: one.base
                    text: one.value === null || one.value === undefined ? "" : one.kind === "text" ? String(one.value) : one.kind === "number" ? String(one.value) : ""
                    onSubmitted: setBtn.clicked()
                }
                Button {
                    id: setBtn
                    text: page.saving ? "Checking…" : "Set"
                    enabled: !page.saving && field.typed !== ""
                    onClicked: {
                        if (one.kind === "number") {
                            const v = Number(field.typed)
                            if (isNaN(v)) { app.say("That isn't a number", "error"); return }
                            page.set(JSON.stringify(v), false)
                        } else if (one.kind === "text") page.set(JSON.stringify(field.typed), false)
                        else page.set(field.typed, true)
                    }
                }
            }
        }
        ListRow {
            visible: !!(one.d && one.d.mine)
            icon: "undo"
            label: "Set in this app: " + (one.d && one.d.mine ? one.d.mine : "")
            help: "Take it out, and your files (or NixOS's default) decide it again"
            Button { variant: "outlined"; text: "Reset"; onClicked: page.unset() }
        }

        Heading { text: "Now" }
        ListRow {
            icon: "data_object"
            label: one.d && one.d.valueError ? "Couldn't read its value" : "Value"
            help: one.d ? (one.d.valueError ? one.d.valueError : one.value === undefined ? "…" : JSON.stringify(one.value).slice(0, 400)) : ""
            helpColor: one.d && one.d.valueError ? Colors.error : Colors.on_surface_variant
        }
        ListRow {
            visible: !!(one.d && one.d.yours && one.d.yours.length)
            icon: "description"
            label: "Set in your files"
            help: one.d && one.d.yours ? one.d.yours.join(", ") : ""
        }
        ListRow {
            visible: !!(one.d && one.d.modules)
            icon: "deployed_code"
            label: "Also set by " + (one.d ? one.d.modules : 0) + " NixOS module" + (one.d && one.d.modules === 1 ? "" : "s")
            help: "Lists and sets add up; a single value from your files wins over theirs"
        }

        Heading { text: "Docs" }
        ListRow { icon: "category"; label: "Type"; help: one.d ? one.d.type : "" }
        ListRow { visible: !!(one.d && one.d.default !== null); icon: "settings_backup_restore"; label: "Default"; help: one.d && one.d.default !== null ? one.d.default : "" }
        ListRow { visible: !!(one.d && one.d.example !== null); icon: "lightbulb"; label: "Example"; help: one.d && one.d.example !== null ? one.d.example : "" }
        ListRow { icon: "source"; label: "Declared in"; help: one.d ? one.d.from : "" }
    }
}
