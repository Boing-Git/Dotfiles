import QtQuick
import QtQuick.Layouts
import "settings"

// The apps that run beside any shell: each with its own icon (its .desktop file's words) and Open;
// its row opens its feature. Below, what works like an app without a launcher entry.
Page {
    id: page
    note: "Each is a window of its own that works in every shell, or with none."
    readonly property var about: app.features.filter(f => f.kind === "app")

    Repeater {
        model: app.index.apps
        ListRow {
            id: row
            required property var modelData
            readonly property var f: page.about.find(x => x.app === modelData.id) || null
            appIcon: modelData.icon
            label: modelData.name
            help: modelData.say
            clickable: !!f
            onClicked: app.open({ feature: f.id })
            Button { visible: row.modelData.id !== "guide"; anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; text: "Open"; Accessible.name: "Open " + row.label; onClicked: app.open({ run: row.modelData.command }) }
        }
    }
    Heading { text: "Opened from where you are"; visible: more.features.length > 0 }
    Cards { id: more; Layout.topMargin: 0; Layout.bottomMargin: 16; features: page.about.filter(f => !f.app) }
}
