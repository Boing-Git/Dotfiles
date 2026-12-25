import QtQuick
import QtQuick.Layouts
import "settings"

// Sources: where your packages come from. nixpkgs and every other input of your flake, with where
// each is used; add another (a popular one, or any flake by its address), then take packages from
// it on the Packages page. Adding fetches it and checks your flake still reads, before it stays.
Page {
    id: page
    note: "Your packages come from nixpkgs. Add another source for what it doesn't have, or for another version of something. Sources add packages only: a source's system modules and overlays you still add to flake.nix by hand."
    property var sources: []
    property var popular: []
    property bool loading: true
    property string adding: ""          // the name being fetched
    function load() { app.call(["sources"], j => { page.loading = false; if (j.error) app.say(j.error, "error"); else { page.sources = j.sources; page.popular = j.popular } }) }
    Component.onCompleted: load()
    Connections { target: app; function onRevisionChanged() { page.load() } }

    // the repo's own name, for an address with no name typed
    function nameOf(address) {
        const parts = address.trim().replace(/^[a-z+]+:(\/\/[^\/]+\/)?/, "").replace(/\.git$/, "").split("/")
        return (parts[1] || parts[0] || "").toLowerCase().replace(/[^a-z0-9_-]/g, "-").replace(/^[^a-z_]+/, "")
    }
    function add(name, url) {
        if (page.adding !== "" || url.trim() === "") return
        app.ask = { title: "Add " + name + "?", icon: "add_link", verb: "Add",
            body: "Packages from it are built and run on this computer, so add only a source you trust.\n\n" + url,
            run: () => {
                page.adding = name
                app.call(["source", "add", name, url], j => {
                    page.adding = ""
                    if (j.error) { app.say(j.error, "error"); return }
                    app.changed("added the source " + name)
                    app.say("Added " + name + ". Take packages from it on the Packages page.", "ok")
                    address.clear()
                    called.clear()
                    app.revision++
                })
            } }
    }
    function remove(name) {
        app.ask = { title: "Remove " + name, verb: "Remove", phrase: "remove " + name.toLowerCase(),
            body: "Takes " + name + " out of flake.nix. Nothing in your config uses it.",
            run: () => app.call(["source", "remove", name], j => {
                if (j.error) { app.say(j.error, "error"); return }
                app.changed("removed the source " + name)
                app.say("Removed " + name + ".", "ok")
                app.revision++
            }) }
    }

    Heading { text: "Add a source" }
    GridLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        readonly property bool wide: width >= 620
        columns: wide ? 3 : 1
        columnSpacing: 8
        rowSpacing: 8
        TextField {
            id: address
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            label: "Address"
            supporting: "owner/repo, a GitHub link, or any flake address"
            onSubmitted: go.clicked()
        }
        TextField {
            id: called
            Layout.fillWidth: !parent.wide
            Layout.preferredWidth: 200
            Layout.alignment: Qt.AlignTop
            label: "Name"
            supporting: typed === "" && address.typed !== "" ? "“" + page.nameOf(address.typed) + "” if left empty" : "What you call it here"
            onSubmitted: go.clicked()
        }
        Button {
            id: go
            Layout.alignment: parent.wide ? Qt.AlignTop : Qt.AlignRight
            Layout.topMargin: parent.wide ? 8 : 0
            icon: "add"
            text: page.adding !== "" ? "Fetching…" : "Add"
            enabled: page.adding === "" && address.typed.trim() !== ""
            onClicked: page.add(called.typed.trim() || page.nameOf(address.typed), address.typed)
        }
    }

    Heading { visible: page.popular.length > 0; text: "Popular" }
    Repeater {
        model: page.popular
        ListRow {
            id: pop
            required property var modelData
            icon: "library_add"
            label: modelData.name
            help: modelData.about + "\n" + modelData.url
            Button {
                variant: "tonal"
                icon: "add"
                text: page.adding === pop.modelData.name ? "Fetching…" : "Add"
                enabled: page.adding === ""
                onClicked: page.add(pop.modelData.name, pop.modelData.url)
            }
        }
    }

    Heading { visible: !page.loading; text: "In your flake  ·  " + page.sources.length }
    Skeleton { visible: page.loading; Layout.fillWidth: true; Layout.preferredHeight: 400 }
    Repeater {
        model: page.sources
        ListRow {
            id: src
            required property var modelData
            readonly property bool local: modelData.type === "path"
            icon: local ? "folder" : "cloud_download"
            label: modelData.name
            help: modelData.url + "\n" + (modelData.used.length ? "Used in " + modelData.used.join(", ") : "Nothing uses it yet")
            Button {
                visible: !src.local
                variant: "text"
                icon: "package_2"
                text: "Packages"
                onClicked: app.show("packages", { source: src.modelData.name })
            }
            IconButton {
                icon: "delete"
                tip: src.modelData.removable ? "Remove" : src.modelData.name === "nixpkgs" ? "The whole system is built from it" : "Your config still uses it"
                enabled: src.modelData.removable
                onClicked: page.remove(src.modelData.name)
            }
        }
    }
}
