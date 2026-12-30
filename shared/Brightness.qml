pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screen's brightness, 0..1: a laptop's backlight (brightnessctl) or a monitor over DDC/CI
// (ddcutil). Puffy's and Droplet's sliders, OSDs and brightness keys all go through here.
//   Brightness.value   Brightness.set(0.4)
//
// Many monitors answer nonsense when asked for their level (0, or an old one), so the last level
// set is kept in ~/.local/state/dotfiles-brightness and believed over what a monitor says. Dial-E
// keeps the same file (quickshell/controlcenter/BrightnessLevel.qml), so every shell shows one level.
Singleton {
    id: root

    property real value: 1
    // the first reading isn't a change anyone made: the OSD stays away until this is true
    property bool ready: false

    property string backend: ""     // "backlight", "ddc"
    property string device: ""      // the backlight's name, or the monitor's i2c bus
    property real most: 100         // the level that is 100 %

    function set(v) {
        value = Math.max(0, Math.min(1, v))
        pause.start()
    }

    // ── the last level set ──
    property real kept: -1
    FileView {
        id: keeper
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-brightness"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const v = parseFloat(text())
            if (!(v >= 0 && v <= 1)) return
            root.kept = v
            // (a backlight says how it is itself)
            if (root.backend !== "backlight" && !pause.running && !writer.running) root.value = v
        }
    }

    property bool early: false      // a level was set before the screen was found: still to be sent

    // ── reading ──
    Process {
        running: true
        command: ["sh", "-c", "brightnessctl -m -c backlight info 2>/dev/null && exit 0; "
            + "bus=$(ddcutil detect --brief 2>/dev/null | grep -o '/dev/i2c-[0-9]*' | head -n 1 | grep -o '[0-9]*$'); [ -n \"$bus\" ] || exit 0; "
            + "echo \"ddc $bus $(ddcutil --bus \"$bus\" --terse getvcp 10 2>/dev/null)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n")[0], b = line.split(",")
                // ddc BUS VCP 10 C now most
                const d = line.match(/^ddc (\d+)(?: VCP 10 C (\d+) (\d+))?/)
                if (b.length >= 5 && b[1] === "backlight") {
                    root.device = b[0]
                    root.most = Math.max(1, parseInt(b[4]))
                    if (!root.early) root.value = parseInt(b[2]) / root.most
                    root.backend = "backlight"
                } else if (d) {
                    root.device = d[1]
                    if (parseInt(d[3]) > 0) root.most = parseInt(d[3])
                    if (root.kept < 0 && parseInt(d[2]) > 0) root.value = Math.min(1, parseInt(d[2]) / root.most)
                    root.backend = "ddc"
                }
                settled.start()
                // (asked for before the screen was found)
                if (root.early) { root.early = false; pause.start() }
            }
        }
    }
    Timer { id: settled; interval: 500; onTriggered: root.ready = true }
    // the kernel rewrites the backlight's file at every change, whoever makes it
    FileView {
        path: root.backend === "backlight" ? "/sys/class/backlight/" + root.device + "/actual_brightness" : ""
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const now = parseInt(text()) / root.most
            if (!pause.running && !writer.running && !isNaN(now) && Math.abs(now - root.value) > 0.5 / root.most)
                root.value = now
        }
    }

    // ── writing ── at most one every 100 ms and one at a time (a monitor is slow to answer), the
    // last level asked for always getting there
    Timer {
        id: pause
        interval: 100
        onTriggered: {
            if (writer.running) { restart(); return }
            if (root.backend === "") root.early = true
            root.kept = root.value
            keeper.setText(root.value.toFixed(3) + "\n")
            if (root.backend === "") return
            const raw = String(Math.round(root.value * root.most))
            writer.command = root.backend === "ddc" ? ["ddcutil", "--bus", root.device, "--noverify", "setvcp", "10", raw]
                                                    : ["brightnessctl", "-q", "-c", "backlight", "set", raw]
            writer.running = true
        }
    }
    Process { id: writer }
}
