import QtQuick
import QtQuick.Layouts
import Quickshell
import "settings"

// Unused apps: what your package lists install that you haven't used lately. Apps by their
// windows (screen time, every shell keeps it), commands by fish's history; anything the Dotfiles
// call is left out, since the shells need it. Remove takes it out of its list (rebuild to go).
Page {
    id: page
    note: info.since
        ? "Windows are counted since " + new Date(info.since * 1000).toLocaleDateString(Qt.locale(), "d MMMM") + " (screen time), commands from your fish history. What your Dotfiles call is never listed."
        : "Windows are counted by screen time (it has no days yet), commands from your fish history. What your Dotfiles call is never listed."
    property var info: ({})
    property bool loading: true
    property int days: 30
    function load() {
        loading = true
        app.call(["unused", String(days)], j => { page.loading = false; if (j.error) app.say(j.error, "error"); else page.info = j })
    }
    Component.onCompleted: load()
    Connections { target: app; function onRevisionChanged() { page.load() } }
    onDaysChanged: load()

    function when(t) {
        if (!t) return "not used in the time tracked"
        return "last used " + new Date(t * 1000).toLocaleDateString(Qt.locale(), "d MMMM yyyy")
    }

    ListRow {
        icon: "date_range"
        label: "Not used in"
        ButtonGroup {
            model: [{ id: "30", label: "30 days" }, { id: "60", label: "60 days" }, { id: "90", label: "90 days" }]
            current: String(page.days)
            onPicked: id => page.days = Number(id)
        }
    }
    Skeleton { visible: page.loading && !page.info.apps; Layout.fillWidth: true; Layout.preferredHeight: 400 }
    Repeater {
        model: [{ app: true, title: "Apps", help: "" }, { app: false, title: "Commands and libraries", help: "Some are libraries other apps use without you knowing (image formats, plugins): remove those only if you're sure." }]
        ColumnLayout {
            id: group
            required property var modelData
            readonly property var rows: (page.info.apps || []).filter(a => a.app === modelData.app)
            visible: rows.length > 0
            Layout.fillWidth: true
            spacing: 0
            Heading { text: group.modelData.title + "  ·  " + group.rows.length }
            Txt {
                visible: group.modelData.help !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.bottomMargin: 4
                role: "bodySmall"
                wrapMode: Text.Wrap
                color: Colors.on_surface_variant
                text: group.modelData.help
            }
            Repeater {
                model: group.rows
                ListRow {
                    id: row
                    required property var modelData
                    icon: row.modelData.app ? "apps" : "terminal"
                    image: !row.modelData.icon ? "" : row.modelData.icon.startsWith("/") ? "file://" + row.modelData.icon : Quickshell.iconPath(row.modelData.icon, true)
                    label: row.modelData.name
                    help: page.when(row.modelData.last) + (row.modelData.commands.length && !row.modelData.app ? " · " + row.modelData.commands.join(", ") : "") + " · " + row.modelData.file
                    Button {
                        visible: row.modelData.removable
                        variant: "outlined"
                        text: "Remove"
                        onClicked: app.removePackage(row.modelData)
                    }
                    Txt { visible: !row.modelData.removable; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Colors.on_surface_variant; text: "edit by hand" }
                }
            }
        }
    }
    Txt {
        visible: !page.loading && !!page.info.apps && page.info.apps.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyLarge"
        color: Colors.on_surface_variant
        text: "You've used everything in your lists in the last " + page.days + " days."
    }
}
