import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Screen time (Puffy's Extras list, in the app's look): how long each app had you today, from
// the tracker every shell shares (scripts/parts/screentime.py json), busiest first, each with its share.
Page {
    id: page
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    property var usage: ({ on: true, days: [] })
    Process {
        id: reader
        running: true
        command: [page.dotfiles + "/scripts/dotfiles", "screentime", "json", "1"]
        stdout: StdioCollector { onStreamFinished: { try { page.usage = JSON.parse(text) } catch (e) {} } }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: reader.running = true }

    readonly property var today: usage.days && usage.days.length ? usage.days[0].apps : ({})
    readonly property var apps: Object.keys(today).sort((a, b) => today[b] - today[a])
    readonly property real total: Object.values(today).reduce((a, b) => a + b, 0)
    function pretty(s) {
        const m = Math.floor(s / 60)
        return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m >= 1 ? m + " min" : "< 1 min"
    }
    note: usage.on === false ? "Screen time is off (All shells → Settings), so nothing is counted." : "Today: " + pretty(total)

    Heading { text: "Today" }
    Txt {
        visible: page.apps.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "Nothing counted yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: page.apps
        ColumnLayout {
            id: app
            required property string modelData
            readonly property var entry: DesktopEntries.heuristicLookup(modelData)
            readonly property real share: page.total > 0 ? page.today[modelData] / page.total : 0
            Layout.fillWidth: true
            spacing: 0
            ListRow {
                icon: "apps"
                label: app.entry ? app.entry.name : app.modelData
                help: page.pretty(page.today[app.modelData]) + "   ·   " + Math.round(app.share * 100) + "%"
            }
            // its share of the day: M3's linear progress (4 px track, the active part primary)
            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 56
                Layout.rightMargin: 16
                Layout.bottomMargin: 8
                implicitHeight: 4
                radius: 2
                color: Colors.secondary_container
                Rectangle { width: Math.max(4, parent.width * app.share); height: parent.height; radius: 2; color: Colors.primary }
            }
        }
    }
}
