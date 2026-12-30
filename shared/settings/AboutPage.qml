import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// This computer: how big its screen draws, the free space on its drives, and what it is, as fastfetch sees it.
Page {
    id: page
    note: "This computer: its screen, its drives and what it is made of."

    // ── the screen ── each one's scale, changed at once. Hyprland's config sets it again when it is next read
    readonly property var scales: [1, 1.25, 1.5, 2]
    function setScale(m, scale) {
        const o = m.lastIpcObject
        Quickshell.execDetached(["hyprctl", "eval", `hl.monitor({ output = "${m.name}", mode = "${m.width}x${m.height}@${(o.refreshRate || 60).toFixed(2)}", position = "${m.x}x${m.y}", scale = ${scale} })`])
        asked.restart()
    }
    Timer { id: asked; interval: 400; onTriggered: Hyprland.refreshMonitors() }
    Component.onCompleted: Hyprland.refreshMonitors()

    // ── the drives ── (nothing under 100 MB: the firmware's own little ones)
    property var drives: []
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: df.running = true }
    Process {
        id: df
        command: ["df", "-B1", "--output=size,avail,pcent,target", "-x", "tmpfs", "-x", "devtmpfs", "-x", "squashfs", "-x", "overlay", "-x", "efivarfs"]
        stdout: StdioCollector {
            onStreamFinished: page.drives = text.trim().split("\n").slice(1).map(l => l.trim().split(/\s+/))
                .map(p => ({ size: +p[0], free: +p[1], used: parseInt(p[2]) || 0, place: p.slice(3).join(" ") })).filter(d => d.size >= 104857600)
        }
    }
    // (as the disk widget counts: 1 GB is 1000 MB)
    function gb(bytes) { return bytes >= 1e10 ? (bytes / 1e9).toFixed(0) + " GB" : bytes >= 1e9 ? (bytes / 1e9).toFixed(1) + " GB" : (bytes / 1e6).toFixed(0) + " MB" }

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

    Heading { text: "Screen scale" }
    Repeater {
        model: Hyprland.monitors
        ListRow {
            id: screenRow
            required property var modelData
            icon: "fit_screen"
            label: modelData.name
            help: modelData.width + " × " + modelData.height + ". Bigger draws everything larger. It lasts until Hyprland reads its config again."
            ButtonGroup {
                model: page.scales.map(s => ({ id: String(s), label: s + "×" }))
                current: String(screenRow.modelData.scale)
                onPicked: id => page.setScale(screenRow.modelData, +id)
            }
        }
    }

    Heading { text: "Storage" }
    Repeater {
        model: page.drives
        ListRow {
            id: drive
            required property var modelData
            icon: "hard_drive"
            label: modelData.place
            help: page.gb(modelData.free) + " free of " + page.gb(modelData.size)
            clickable: true
            onClicked: Qt.openUrlExternally("file://" + modelData.place)
            under: Rectangle {
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Colors.secondary_container
                Accessible.role: Accessible.ProgressBar
                Accessible.name: drive.modelData.used + "% full"
                Rectangle {
                    width: Math.max(height, parent.width * drive.modelData.used / 100)
                    height: parent.height
                    radius: 4
                    // (nearly full: it says so)
                    color: drive.modelData.used >= 90 ? Colors.error : Colors.primary
                }
            }
        }
    }

    Heading { text: "About" }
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
