import QtQuick
import QtQuick.Layouts
import "settings"

// Home Manager: what it does for your user, read from the config (`omniformis nixos home`): the
// programs and services it runs, the home options this app set, the packages it installs and
// the files it links into your home. Yours is a NixOS module, so every rebuild builds it too.
// A program or setting opens on the Options page; packages are added and removed on Packages
// ("Just me").
Page {
    id: page
    property var info: ({})
    property bool loading: true
    property bool allFiles: false
    function load() {
        app.call(["home"], j => { page.loading = false; if (j.error) app.say(j.error, "error"); else page.info = j })
    }
    Component.onCompleted: load()
    Connections { target: app; function onRevisionChanged() { page.load() } }
    readonly property var mine: Object.keys(info.mine || {}).sort()
    note: info.user ? "Home Manager sets up " + info.user + "'s programs, settings and files (state version " + info.stateVersion + "). It's built with every rebuild."
        : loading ? "Reading Home Manager's part of your config… The first time takes a few seconds." : ""

    Skeleton { visible: page.loading; Layout.fillWidth: true; Layout.preferredHeight: 400 }

    // ── what it runs: programs, then services ──
    Repeater {
        model: [{ key: "programs", title: "Programs it sets up" }, { key: "services", title: "Services it runs" }]
        ColumnLayout {
            id: group
            required property var modelData
            readonly property var rows: page.info[modelData.key] || []
            visible: rows.length > 0
            Layout.fillWidth: true
            spacing: 2
            Heading { text: group.modelData.title + "  ·  " + group.rows.length }
            Repeater {
                model: group.rows
                ListRow {
                    required property var modelData
                    label: modelData.name
                    help: (modelData.about || "").replace(/\s+/g, " ")
                    clickable: true
                    onClicked: app.show("options", { option: modelData.option })
                    SymbolIcon { size: 20; text: "chevron_right"; color: Colors.on_surface_variant }
                }
            }
        }
    }

    // ── home options this app set ──
    Heading { visible: page.mine.length > 0; text: "Set in this app  ·  " + page.mine.length }
    Repeater {
        model: page.mine
        ListRow {
            required property string modelData
            label: modelData.slice((page.info.prefix || "").length)
            help: "set here: " + page.info.mine[modelData]
            clickable: true
            onClicked: app.show("options", { option: modelData })
            SymbolIcon { size: 20; text: "chevron_right"; color: Colors.on_surface_variant }
        }
    }

    // ── packages: all it installs, changed on the Packages page ──
    RowLayout {
        visible: (page.info.packages || []).length > 0
        Layout.fillWidth: true
        Heading { text: "Packages it installs  ·  " + (page.info.packages || []).length }
        Button {
            Layout.topMargin: 12
            variant: "text"
            icon: "package_2"
            text: "Add or remove"
            onClicked: app.show("packages", { target: "home" })
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: page.info.packages || []
            Chip { required property string modelData; clickable: false; text: modelData }
        }
    }

    // ── the files it links into your home (the first ten until asked) ──
    RowLayout {
        visible: (page.info.files || []).length > 0
        Layout.fillWidth: true
        Layout.topMargin: 8
        Heading { text: "Files it links into your home  ·  " + (page.info.files || []).length }
        Button {
            visible: (page.info.files || []).length > 10
            Layout.topMargin: 12
            variant: "text"
            icon: page.allFiles ? "expand_less" : "expand_more"
            text: page.allFiles ? "Show fewer" : "Show all"
            onClicked: page.allFiles = !page.allFiles
        }
    }
    Repeater {
        model: (page.info.files || []).slice(0, page.allFiles ? undefined : 10)
        ListRow {
            required property string modelData
            label: "~/" + modelData
        }
    }
}
