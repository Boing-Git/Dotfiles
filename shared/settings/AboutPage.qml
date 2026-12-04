import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// About (Puffy's page, in the app's look): this computer, as fastfetch sees it.
Page {
    id: page
    note: "This computer, as fastfetch sees it."

    readonly property var rows: [
        { key: "OS", icon: "deployed_code" }, { key: "Host", icon: "computer" }, { key: "Kernel", icon: "terminal" },
        { key: "CPU", icon: "memory" }, { key: "GPU", icon: "developer_board" }, { key: "Memory", icon: "memory_alt" },
        { key: "WM", icon: "desktop_windows" }, { key: "Uptime", icon: "schedule" }
    ]
    property var facts: ({})
    Process {
        running: true
        command: ["fastfetch", "--pipe", "--logo", "none"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = {}
                for (const line of text.replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "").split("\n")) {
                    // (your fastfetch config puts an icon before each key)
                    const m = line.match(/([A-Za-z][A-Za-z ]*?):\s*(.+)$/)
                    if (m && !(m[1] in f)) f[m[1]] = m[2].trim()
                }
                page.facts = f
            }
        }
    }

    Heading { text: "This computer" }
    Repeater {
        model: page.rows.filter(r => page.facts[r.key])
        ListRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.key
            help: page.facts[modelData.key]
        }
    }
    Txt {
        visible: Object.keys(page.facts).length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "Asking fastfetch…"
        color: Colors.on_surface_variant
    }
}
