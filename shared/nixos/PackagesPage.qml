import QtQuick
import QtQuick.Layouts
import "settings"

// Packages: what your lists install, and every package nixpkgs has (searched on this computer,
// for the nixpkgs your flake has locked). Add puts it in your main list, for everyone or just
// you; Remove takes it out of the file it's in. The button beside the search picks another source
// (SourcesPage) to search instead.
Page {
    id: page
    note: "Search, then add what you want. It goes into your config and installs at the next build."
        + (source === "nixpkgs" ? "" : " Some sources can't list everything they have (NUR lists none of its people's packages): type the full name then, such as repos.owner.package.")
    property var installed: []
    property bool loading: true
    property var results: []
    property bool searching: false
    property string query: ""
    property string target: "system"
    property string source: "nixpkgs"
    readonly property var sources: ["nixpkgs"].concat((app.info.inputs || []).filter(i => i.type !== "path" && i.name !== "nixpkgs").map(i => i.name))
    property string adding: ""          // a package of another source being read (it takes a few seconds)
    onSourceChanged: { results = []; search() }
    function load() { app.call(["packages"], j => { page.loading = false; if (j.error) app.say(j.error, "error"); else page.installed = j }) }
    Component.onCompleted: { load(); take() }
    Connections { target: app; function onRevisionChanged() { page.load() } }
    Connections { target: app; function onSeedChanged() { page.take() } }
    // the sidebar's search (or a Discover card) sent you here with a package's name
    function take() {
        const s = app.seed
        if (!s || s.place !== "packages") return
        app.seed = null
        bar.text = s.query || ""
        if (s.target) page.target = s.target
        page.source = s.source || "nixpkgs"
    }

    Timer { id: wait; interval: 300; onTriggered: page.search() }
    property int asked: 0
    function search() {
        const q = page.query.trim()
        const n = ++asked
        if (q === "") { results = []; searching = false; return }
        searching = true
        app.call(["search", q, "--from", page.source], j => {
            if (n !== page.asked) return            // a newer search is on its way
            page.searching = false
            if (j.error) { app.say(j.error, "error"); page.results = [] } else page.results = j
        })
    }
    function add(attr) {
        if (page.adding !== "") return
        page.adding = attr
        app.call(["add", attr, page.target, "--from", page.source], j => {
            page.adding = ""
            if (j.error) { app.say(j.error, "error"); return }
            app.changed("added " + j.added)
            app.say("Added " + j.added + " to " + j.file + ". Rebuild to install it.", "ok")
            page.load()
            page.search()
        })
    }

    // pinned over the list it searches (M3's search bar)
    header: RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        spacing: 16
        SearchBar {
            id: bar
            Layout.fillWidth: true
            placeholder: "Search " + page.source
            onTextChanged: {
                page.query = text

                // (from the first letter: "Nothing is called that" would show while it waits for the next one)
                page.searching = text.trim() !== ""
                wait.restart()
            }
        }
        Button {
            id: from
            visible: page.sources.length > 1
            variant: "outlined"
            icon: "hub"
            text: page.source
            onClicked: page.menu.open(from, page.sources, page.sources, page.source, v => page.source = v)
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
        text: "Searching… The first search reads all of " + page.source + " once (up to 30 s); after that it's instant."
    }
    Txt {
        visible: page.query !== "" && !page.searching && page.results.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        color: Colors.on_surface_variant
        wrapMode: Text.Wrap
        text: "Nothing in " + page.source + " is called that."
            + (page.source === "nixpkgs" ? "" : " Some sources (NUR) can't list their packages: type the full name, such as repos.owner.package, and add it.")
    }
    // a source that can't be listed: its package by its full name, checked before it goes in
    ListRow {
        visible: page.source !== "nixpkgs" && !page.searching && page.results.length === 0 && /^[A-Za-z_][\w'-]*(\.[A-Za-z_][\w'-]*)*$/.test(page.query.trim())
        icon: "package_2"
        label: page.query.trim()
        help: "From " + page.source + ", if it has it"
        Button {
            variant: "tonal"
            text: page.adding !== "" ? "Checking…" : "Add"
            icon: "add"
            enabled: page.adding === ""
            onClicked: page.add(page.query.trim())
        }
    }
    Heading { visible: page.query !== "" && page.results.length > 0; text: "In " + page.source }
    Repeater {
        model: page.query !== "" ? page.results : []
        ListRow {
            id: hit
            required property var modelData
            readonly property bool have: modelData[page.target]
            appIcon: modelData.attr
            label: modelData.attr + (modelData.version ? "  " + modelData.version : "")
            help: modelData.description
            Chip { clickable: false; visible: hit.have; text: "In your list"; icon: "check"; selected: true }
            Button {
                visible: !hit.have
                variant: "tonal"
                text: page.source !== "nixpkgs" && page.adding === hit.modelData.attr ? "Checking…" : "Add"
                icon: "add"
                enabled: page.adding === ""
                onClicked: page.add(hit.modelData.attr)
            }
        }
    }

    // ── what your lists install ── (first what this app added, since it started to remember:
    // Clear all takes those out at once; your own lines stay)
    readonly property var added: installed.filter(p => p.added)
    function clearAdded() {
        app.ask = { title: "Remove what the app added", verb: "Remove all", phrase: "clear all",
            body: "Takes " + page.added.map(p => p.name).join(", ") + " out of your lists. Packages you wrote in yourself stay. They're uninstalled at the next rebuild.",
            run: () => app.call(["clear", "packages"], j => {
                if (j.error) { app.say(j.error, "error"); return }
                if (j.removed.length) app.changed("removed " + j.removed.join(", "))
                app.say("Took out " + j.removed.length + (j.removed.length === 1 ? " package" : " packages")
                    + (j.kept.length ? ". " + j.kept.join(", ") + " share a line with others: take them out by hand." : ". Rebuild to uninstall them."), j.kept.length ? "error" : "ok")
                app.revision++
            }) }
    }
    Skeleton { visible: page.loading && page.query === ""; Layout.fillWidth: true; Layout.preferredHeight: 400 }
    Repeater {
        model: page.query !== "" || page.loading ? [] : (page.added.length ? [{ kind: "added", title: "Added in this app" }] : [])
            .concat([{ kind: "system", title: "For everyone" }, { kind: "home", title: "Just for you (Home Manager)" }])
        ColumnLayout {
            id: group
            required property var modelData
            readonly property var rows: (modelData.kind === "added" ? page.added : page.installed.filter(p => p.kind === modelData.kind))
                .slice().sort((a, b) => a.name.localeCompare(b.name))
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Heading { text: group.modelData.title + "  ·  " + group.rows.length }
                Button {
                    visible: group.modelData.kind === "added"
                    Layout.topMargin: 12
                    variant: "text"
                    icon: "clear_all"
                    text: "Clear all"
                    onClicked: page.clearAdded()
                }
            }
            Repeater {
                model: group.rows
                ListRow {
                    id: inst
                    required property var modelData
                    appIcon: modelData.name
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
