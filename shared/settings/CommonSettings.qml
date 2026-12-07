import QtQuick
import Quickshell
import Quickshell.Io
import "dial-e/primitive" as P

// What every shell shares, on one page: which shell runs (scripts/shell switch; this window stays
// open through it), Screen time (scripts/screentime.py on | off) and the screen AI's model
// (screenpilot backend claude | local). Each shell reads those two from the same place; Dial-E's
// copy in its Prefs is set too, so its Screen time tile follows at once.
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string error: ""
    property bool screenTime: true
    property bool claude: false
    signal failed(string text)

    readonly property var items: [
        { id: "shell", group: "Shell", label: "Shell", help: "The shell that runs now. Pick another to switch to it (this window stays open).", type: "choice",
          value: Shells.running || "dial-e", options: ["dial-e", "puffy", "droplet"],
          optionLabels: ["Dial-E", "Puffy", "Droplet"].map((l, i) => Shells.rework.indexOf(["dial-e", "puffy", "droplet"][i]) >= 0 ? l + " (rework)" : l) },
        { id: "screenTime", group: "Every shell", label: "Screen time", help: "Counts how long each app is used, for every shell's Screen time. Off stops the counting.", type: "bool", value: screenTime },
        { id: "claude", group: "Every shell", label: "Screen AI uses Claude", help: "screenpilot (Super + Shift + A) sends its screenshots to Anthropic. Off: the local model, nothing leaves this computer.", type: "bool", value: claude }
    ]

    function set(id, value) {
        if (id === "shell" && Shells.rework.indexOf(value) >= 0) { failed("That shell is being reworked: it can't be switched to for now"); return }
        if (id === "shell") { if (value !== Shells.running) run([dotfiles + "/scripts/shell", "switch", value], () => Shells.running = value); return }
        if (id === "screenTime") { screenTime = value; run([dotfiles + "/scripts/screentime.py", value ? "on" : "off"]) }
        if (id === "claude") { claude = value; run(["screenpilot", "backend", value ? "claude" : "local"]) }
        if (!dry) P.Prefs.set(id === "claude" ? "screenAiClaude" : id, value)
    }
    property var _then: null
    function run(args, then) {
        if (dry) { console.info("settings (dry): " + JSON.stringify(args)); return }
        _then = then || null
        setter.command = args
        setter.running = true
    }

    Process {
        running: true
        command: [src.dotfiles + "/scripts/screentime.py", "status"]
        stdout: StdioCollector { onStreamFinished: src.screenTime = text.trim() !== "off" }
    }
    Process {
        running: true
        command: ["screenpilot", "backend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) src.claude = text.trim() === "claude" }
    }
    Process {
        id: setter
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) src.failed(err.text.trim().split("\n")[0] || "That didn't take")
            else if (src._then) src._then()
        }
    }
}
