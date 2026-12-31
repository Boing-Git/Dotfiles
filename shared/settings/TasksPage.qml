import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// The task manager (Puffy's page, in the app's look): CPU, GPU and memory use, the busiest
// processes (by CPU, memory or GPU; the search box narrows them; end one), and what Hyprland starts
// with you (hypr/modules/autostart.lua: switch one off or on, add one, clear the switched-off ones).
Page {
    id: page
    property string query: ""
    signal failed(string text)
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property string autostartFile: dotfiles + "/hypr/modules/autostart.lua"

    // ── use ──
    property string cpu: "…"
    property string gpu: "…"
    property string ram: "…"
    Process {
        id: cpuProc
        command: ["sh", "-c", "top -bn1 | grep 'Cpu(s)' | awk '{print $2 + $4}'"]
        stdout: StdioCollector { onStreamFinished: page.cpu = text.trim() + "%" }
    }
    Process {
        id: gpuProc
        command: ["sh", "-c", "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: page.gpu = text.trim() ? text.trim() + "%" : "—" }
    }
    Process {
        id: ramProc
        command: ["free", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = (text.split("\n")[1] || "").split(/\s+/)
                if (m.length >= 3) page.ram = (m[2] / 1024).toFixed(1) + " of " + (m[1] / 1024).toFixed(1) + " GiB"
            }
        }
    }

    // ── processes ──
    property string sortBy: "cpu"
    // every process, and what the GPU's take of its memory (MB by pid): each order is made from these, so changing it
    // shows at once
    property var all: []
    property var gpuUse: ({})

    // (searched before the busiest 15 are taken, so an idle process is found too)
    readonly property string find: query.trim().toLowerCase()
    readonly property var procs: all.filter(p => (sortBy !== "gpu" || p.pid in gpuUse) && (!find || p.name.toLowerCase().indexOf(find) >= 0 || p.pid.indexOf(find) >= 0))
        .sort((a, b) => sortBy === "gpu" ? gpuUse[b.pid] - gpuUse[a.pid] : b[sortBy] - a[sortBy]).slice(0, 15)
        .map(p => ({ pid: p.pid, name: p.name, use: sortBy === "gpu" ? gpuUse[p.pid] + " MB of GPU memory" : p.cpu + "% CPU   ·   " + p.mem + "% memory" }))
    Process {
        id: psProc
        command: ["ps", "-axo", "pid,%cpu,%mem,args"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.trim().split("\n")) {
                    const p = line.trim().split(/\s+/)
                    if (p.length < 4 || !/^\d+$/.test(p[0]) || p[3] === "ps" || p[3][0] === "[") continue     // ([…]: the kernel's own)
                    // the program's own name from its path (ps's short name is cut at 15
                    // letters, and a Nix wrapper's is ".zen-wrapped": zen)
                    const name = p[3].split("/").pop().replace(/^\./, "").replace(/-wrapped$/, "")
                    out.push({ pid: p[0], name: name, cpu: +p[1], mem: +p[2] })
                }
                page.all = out
            }
        }
    }
    Process {
        id: gpuPs
        command: ["sh", "-c", "nvidia-smi 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                // its process table: | GPU GI CI PID Type Name Memory |. Names can hold spaces or be cut: ps has them
                const out = {}
                for (const line of text.split("\n")) {
                    const m = line.match(/\s(\d+)\s+(?:C\+G|C|G)\s.*?(\d+)MiB\s*\|/)
                    if (m) out[m[1]] = +m[2]
                }
                page.gpuUse = out
            }
        }
    }
    Process { id: killer; onExited: psProc.running = true }
    // ending a process takes two clicks: × asks, "End it" sends TERM (it can save and quit); one
    // still listed after that gets "Force quit" (KILL) the next time. Kept here, not in the rows:
    // they're made again with every refresh
    property string asking: ""
    property var termed: []
    Timer { id: stopAsking; interval: 4000; onTriggered: page.asking = "" }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        property int n: 0
        onTriggered: {
            cpuProc.running = true; gpuProc.running = true; ramProc.running = true
            // the process list every 4 s
            if (n++ % 2 === 0) { psProc.running = true; gpuPs.running = true }
        }
    }

    // ── autostart ── `hl.exec_cmd("…")` lines, `-- ` in front when switched off
    property var autostart: []
    Process {
        id: autoReader
        running: true
        command: ["cat", page.autostartFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const l of text.split("\n")) {
                    const m = l.trim().match(/^(--\s*)?hl\.exec_cmd\("([^"]+)"\)/)
                    // the same command twice (autostart.lua has two blocks) is one row: sed switches both
                    if (m && !out.some(a => a.cmd === m[2])) out.push({ cmd: m[2], on: !m[1] })
                }
                page.autostart = out
            }
        }
    }
    Process {
        id: autoWriter
        stderr: StdioCollector { id: autoErr }
        onExited: code => { if (code !== 0) page.failed(autoErr.text.trim() || "Couldn't change autostart.lua"); autoReader.running = true }
    }
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    function write(proc, args) {
        if (dry) { console.info("settings (dry): " + JSON.stringify(args)); return }
        proc.exec(args)
    }
    // the command as sed sees it, literally
    function sedQuote(s) { return s.replace(/[\\\/.*\[\]^$&]/g, "\\$&") }
    function setAuto(cmd, on) {
        const c = sedQuote(cmd)
        page.write(autoWriter, ["sed", "-i", on ? "s/^[[:space:]]*--[[:space:]]*hl\\.exec_cmd(\"" + c + "\")/    hl.exec_cmd(\"" + c + "\")/"
                                         : "s/^[[:space:]]*hl\\.exec_cmd(\"" + c + "\")/    -- hl.exec_cmd(\"" + c + "\")/", autostartFile])
    }
    function addAuto(cmd) {
        if (!cmd.trim() || /["\n]/.test(cmd)) { failed("A command without quotes, on one line"); return }
        page.write(autoWriter, ["sed", "-i", "s/^ end)/    hl.exec_cmd(\"" + sedQuote(cmd.trim()) + "\")\\n end)/", autostartFile])
    }

    Heading { text: "Use" }
    ListRow { icon: "memory"; label: "CPU"; help: page.cpu }
    ListRow { icon: "developer_board"; label: "GPU"; help: page.gpu }
    ListRow { icon: "memory_alt"; label: "Memory"; help: page.ram }

    Heading { text: "Processes" }
    ButtonGroup {
        Layout.bottomMargin: 8
        model: [{ id: "cpu", label: "CPU" }, { id: "mem", label: "Memory" }, { id: "gpu", label: "GPU" }]
        current: page.sortBy
        onPicked: id => page.sortBy = id
    }
    Txt {
        visible: page.sortBy === "gpu" && !page.find && page.procs.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "Nothing on the GPU that this can see (it reads NVIDIA's list)"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: page.procs
        ListRow {
            required property var modelData
            readonly property var entry: DesktopEntries.applications.values.length >= 0 ? DesktopEntries.heuristicLookup(modelData.name) : null
            appIcon: entry && entry.icon ? entry.icon : modelData.name
            label: modelData.name
            help: "PID " + modelData.pid + "   ·   " + modelData.use
            IconButton {
                visible: page.asking !== modelData.pid
                icon: "close"; tip: "End it"
                onClicked: { page.asking = modelData.pid; stopAsking.restart() }
            }
            Button {
                readonly property bool force: page.termed.indexOf(modelData.pid) >= 0
                visible: page.asking === modelData.pid
                variant: "text"
                text: force ? "Force quit" : "End it"
                onClicked: {
                    const hard = force      // (read first: adding it to `termed` flips `force`)
                    page.asking = ""
                    if (!hard) page.termed = page.termed.concat([modelData.pid])
                    page.write(killer, hard ? ["kill", "-9", modelData.pid] : ["kill", modelData.pid])
                }
            }
        }
    }

    Heading { text: "Starts with you" }
    Repeater {
        model: page.autostart
        ListRow {
            required property var modelData
            label: modelData.cmd
            help: modelData.on ? "" : "Off"
            clickable: true
            onClicked: page.setAuto(modelData.cmd, !modelData.on)
            Toggle { checked: modelData.on; onToggled: v => page.setAuto(modelData.cmd, v) }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 8
        TextField { id: newCmd; Layout.fillWidth: true; label: "Add a command"; onSubmitted: t => { page.addAuto(t); newCmd.clear() } }
        Button { text: "Add"; onClicked: newCmd.submitted(newCmd.typed) }
        Button {
            text: "Clear switched-off"
            variant: "outlined"
            visible: page.autostart.some(a => !a.on)
            onClicked: page.write(autoWriter, ["sed", "-i", "/^[[:space:]]*--[[:space:]]*hl\\.exec_cmd/d", page.autostartFile])
        }
    }
}
