import QtQuick
import QtQuick.Layouts
import "settings"

// Packages: what your lists install, and every package nixpkgs has (searched on this computer,
// for the nixpkgs your flake has locked). Add puts it in your main list, for everyone or just
// you; Remove takes it out of the file it's in.
Page {
    id: page
    note: "Search nixpkgs, then add what you want. It goes into your config and installs at the next build."
    property var installed: []
    property var results: []
    property bool searching: false
    property string query: ""
    property string target: "system"
    function load() { app.call(["packages"], j => { if (j.error) app.say(j.error, "error"); else page.installed = j }) }
    Component.onCompleted: load()
    Connections { target: app; function onRevisionChanged() { page.load() } }

    Timer { id: wait; interval: 300; onTriggered: page.search() }
    property int asked: 0
    function search() {
        const q = page.query.trim()
        if (q === "") { results = []; searching = false; return }
        searching = true
        const n = ++asked
        app.call(["search", q], j => {
            if (n !== page.asked) return            // a newer search is on its way
            page.searching = false
            if (j.error) { app.say(j.error, "error"); page.results = [] } else page.results = j
        })
    }
    function add(attr) {
        app.call(["add", attr, page.target], j => {
            if (j.error) { app.say(j.error, "error"); return }
            app.changed("added " + attr)
            app.say("Added " + attr + " to " + j.file + ". Rebuild to install it.", "ok")
            page.load()
            page.search()
        })
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.bottomMargin: 8
        spacing: 16
        SearchBar {
            Layout.fillWidth: true
            placeholder: "Search nixpkgs"
            onTextChanged: { page.query = text; wait.restart() }
        }
        ButtonGroup {
            model: [{ id: "system", label: "Everyone" }, { id: "home", label: "Just me" }]
            current: page.target
            onPicked: id => page.target = id
        }
    }

    // ── search results ──
    Txt {
        visible: page.query !== "" && page.searching && page.results.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Searching… The first search reads all of nixpkgs once (about 30 s); after that it's instant."
    }
    Txt {
        visible: page.query !== "" && !page.searching && page.results.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        color: Colors.on_surface_variant
        text: "Nothing in nixpkgs is called that."
    }
    Heading { visible: page.query !== "" && page.results.length > 0; text: "In nixpkgs" }
    Repeater {
        model: page.query !== "" ? page.results : []
        ListRow {
            id: hit
            required property var modelData
            readonly property bool have: modelData[page.target]
            icon: "package_2"
            label: modelData.attr + (modelData.version ? "  " + modelData.version : "")
            help: modelData.description
            Chip { visible: hit.have; text: "In your list"; icon: "check"; selected: true }
            Button {
                visible: !hit.have
                variant: "tonal"
                text: "Add"
                icon: "add"
                onClicked: page.add(hit.modelData.attr)
            }
        }
    }

    // ── what your lists install ──
    Repeater {
        model: page.query === "" ? [{ kind: "system", title: "For everyone" }, { kind: "home", title: "Just for you (Home Manager)" }] : []
        ColumnLayout {
            id: group
            required property var modelData
            readonly property var rows: page.installed.filter(p => p.kind === modelData.kind).sort((a, b) => a.name.localeCompare(b.name))
            Layout.fillWidth: true
            spacing: 0
            Heading { text: group.modelData.title + "  ·  " + group.rows.length }
            Repeater {
                model: group.rows
                ListRow {
                    id: inst
                    required property var modelData
                    icon: modelData.note.startsWith("from") ? "cloud_download" : modelData.note ? "construction" : "package_2"
                    label: modelData.name
                    help: (modelData.note ? modelData.note + " · " : "") + modelData.file + ":" + modelData.line
                    IconButton {
                        icon: inst.modelData.removable ? "delete" : "edit_off"
                        tip: inst.modelData.removable ? "Remove" : "It shares its line with others: edit " + inst.modelData.file + " by hand"
                        enabled: inst.modelData.removable
                        onClicked: app.removePackage(inst.modelData)
                    }
                }
            }
        }
    }
}
