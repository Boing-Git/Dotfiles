import QtQuick
import Quickshell
import Quickshell.Io
import "dial-e/primitive" as P

// What every shell shares, on one page: which shell runs (scripts/shell switch; this window stays
// open through it), Screen time (scripts/parts/screentime.py on | off) and the screen AI's model
// (freehand backend local | magnitude | claude). Each shell reads those two from the same place; Dial-E's
// copy in its Prefs is set too, so its Screen time tile follows at once. The rest every shell
// reads from Shared.qml (Do not disturb, the AI, the text font…). And the equalizer
// (scripts/equalizer: five bands in front of all the sound, whichever shell runs).
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string error: ""
    property bool screenTime: true
    property string screenModel: "local"
    signal failed(string text)

    readonly property var items: [
        { id: "shell", group: "Shell", label: "Shell", help: "The shell that runs now. Pick another to switch to it (this window stays open).", type: "choice",
          value: Shells.running || "dial-e", options: ["dial-e", "puffy", "droplet"],
          optionLabels: ["Dial-E", "Puffy", "Droplet"].map((l, i) => Shells.rework.indexOf(["dial-e", "puffy", "droplet"][i]) >= 0 ? l + " (rework)" : l) },
        { id: "screenTime", group: "Every shell", label: "Screen time", help: "Counts how long each app is used, for every shell's Screen time. Off stops the counting.", type: "bool", value: screenTime },
        { id: "screenModel", group: "Every shell", label: "Screen AI model", help: "What Free Hand (Super + Shift + A) sees the screen with. Ollama and Magnitude keep everything on this computer; Magnitude is for a model bigger than the graphics card, and needs one that can see. Claude sends its screenshots to Anthropic.", type: "choice",
          value: screenModel, default: "local", options: ["local", "magnitude", "claude"], optionLabels: ["Ollama", "Magnitude", "Claude"] },
        { id: "dnd", group: "Every shell", label: "Do not disturb", help: "New notifications don't pop out: they wait in the control center.", type: "bool", value: Shared.dnd, default: false },
        { id: "assistant", group: "Every shell", label: "Ask the AI", help: "The AI in every shell (Super + A): ask it a question, or for a change such as “bigger gaps”.", type: "bool", value: Shared.assistant, default: true },
        { id: "aiEngine", group: "Every shell", label: "AI engine", help: "What runs the local AI. Magnitude spreads a model over the graphics card, the memory and the SSD, so one bigger than the card still runs, only slower (docs/assistant.md says how to get it)." + (ai.why ? "\n" + ai.why : ""), type: "choice",
          value: Shared.aiEngine, default: "ollama", options: ["ollama", "magnitude"], optionLabels: ["Ollama", "Magnitude"] },
        { id: "aiModel", group: "Every shell", label: "AI model", help: "The model that answers, of those " + (Shared.aiEngine === "magnitude" ? "Magnitude" : "Ollama") + " has. A larger one follows long requests better and takes longer.", type: "choice", menu: true,
          value: aiPick, default: "", options: aiModels, optionLabels: aiModels.map(m => m || (Shared.aiEngine === "magnitude" ? "The first it has" : "qwen3:8b (standard)")) },
        { id: "aiGlow", group: "Every shell", label: "AI glow", help: "A light runs round whatever the AI is working in, with dots in its colours inside, and goes out with its answer.", type: "choice", value: Shared.aiGlow, default: "theme",
          options: ["theme", "google", "off"], optionLabels: ["Theme colours", "Google colours", "Off"] },
        { id: "automations", group: "Every shell", label: "Automations", help: "Runs of steps you keep (open Steam and Spotify, play…), in every shell. Ask the AI to make one.", type: "bool", value: Shared.automations, default: true },
        { id: "mascot", group: "Every shell", label: "Mascot", help: "Each shell's mascot, hiding in plain sight.", type: "bool", value: Shared.mascot, default: true },
        { id: "lockTime", group: "Lock screen", label: "Time", help: "The time on every shell's lock screen. Dial-E shows it as its ring of beads, so this one is Droplet's and Puffy's.", type: "choice",
          value: Shared.lockTime, default: "12", options: ["12", "12ap", "24", "off"], optionLabels: ["1:05", "1:05 PM", "13:05", "Off"] },
        { id: "lockDate", group: "Lock screen", label: "Date", help: "The date on every shell's lock screen.", type: "choice",
          value: Shared.lockDate, default: "long", options: ["long", "short", "numbers", "off"], optionLabels: ["Wednesday 16 December", "Wed 16 Dec", "16/12/2026", "Off"] },
        { id: "omniOpen", group: "OmniAction (Super + X)", label: "Open", help: "The copied file's menu offers Open, Open with and Annotate in Satty.", type: "bool", value: Shared.omniOpen, default: true },
        { id: "omniShare", group: "OmniAction (Super + X)", label: "Share", help: "The copied file's menu offers Share: LocalSend to a phone on this Wi-Fi, Telegram, KDE Connect, or an upload link (that one puts the file on 0x0.st, for anyone with the link).", type: "bool", value: Shared.omniShare, default: true },
        { id: "design", group: "Look", label: "Design", help: "The whole desktop at once: every shell, these apps, the windows and the lock screens. Material: M3 Expressive. Liquid Glass: clear, bending what's behind it, with a lit rim. Each shell's own page can still change its part. Game mode and low-spec mode turn glass off.", type: "choice",
          value: Shared.design, default: "material", options: ["material", "glass"], optionLabels: ["Material", "Liquid Glass"] },
        { id: "reduceMotion", group: "Look", label: "Reduce motion", help: "Nothing bounces, spins or drifts in any shell: it settles straight into place. Windows have their own switch (Hyprland → Animations).", type: "bool", value: Shared.reduceMotion, default: false },
        { id: "textFont", group: "Look", label: "Text font", help: "The font of every shell's words.", type: "choice", value: Shared.textFont, default: "Google Sans Flex",
          options: ["Google Sans Flex", "Inter"], optionLabels: ["Google Sans Flex", "Inter"] },
        { id: "musicStretch", group: "Look", label: "Music stretch", help: "How far the loudest music stretches the album art in every shell (the highest pitch at 12 o'clock, the lowest at 6). 0: the music leaves it still.", type: "number",
          value: Shared.musicStretch, default: 0.3, min: 0, max: 0.6, step: 0.05, decimals: 2 },
        { id: "sounds", group: "Sound", label: "Action sounds", help: "How loud Dial-E, Droplet and these windows answer what you do: open, pick, switch, drop, throw away, lock, take a screenshot. A notification sounds too. 0: silent.", type: "number",
          value: Math.round(Shared.sounds * 100), default: 50, min: 0, max: 100, step: 5, unit: "%" },
        { id: "eq", group: "Equalizer", label: "Equalizer", help: "Five bands in front of all the sound, on whichever output plays it. Off: the sound as it comes.", type: "bool", value: eq.on },
        { id: "eqPreset", group: "Equalizer", needs: "eq", label: "Preset", help: "Sets the five bands below; moving one of them makes it Custom.", type: "choice", value: eq.preset,
          options: ["flat", "bass", "treble", "vocal", "loudness", "custom"], optionLabels: ["Flat", "Bass", "Treble", "Vocal", "Loudness", "Custom"] }
    ].concat(["Bass · 60 Hz", "Low mids · 230 Hz", "Mids · 910 Hz", "Upper mids · 3.6 kHz", "Treble · 14 kHz"].map((label, i) => (
        { id: "eq" + i, group: "Equalizer", needs: "eq", label: label, help: "How much louder (or quieter) this band is.", type: "number", unit: " dB",
          value: eq.gains[i] || 0, default: 0, min: -12, max: 12, step: 1, decimals: 0 })))

    // the local AI's engine as it is now: the models it has, and why it can't answer, if so
    // (`dotfiles ask --models`, again after each change)
    property var ai: ({ models: [], why: "" })
    readonly property string aiPick: Shared.aiEngine === "magnitude" ? Shared.aiModelMagnitude : Shared.aiModel
    readonly property var aiModels: [""].concat(ai.models, aiPick && ai.models.indexOf(aiPick) < 0 ? [aiPick] : [])
    onAiPickChanged: aiSoon.restart()
    Connections {
        target: Shared
        function onAiEngineChanged() { src.ai = { models: [], why: "" }; aiSoon.restart() }
    }
    // (once the settings file is written: that's where it reads the engine)
    Timer { id: aiSoon; interval: 300; onTriggered: { if (aiProc.running) restart(); else aiProc.running = true } }

    // the equalizer as scripts/equalizer says it is; one command at a time, the newest of each
    // kind waiting (a dragged band sends a value per step)
    readonly property string eqScript: dotfiles + "/scripts/equalizer"
    property var eq: ({ on: false, preset: "flat", gains: [0, 0, 0, 0, 0] })
    property var _eqNext: ({})
    function eqRun(args) {
        if (dry) { console.info("settings (dry): equalizer " + args.join(" ")); return }
        if (eqProc.running) { const n = Object.assign({}, _eqNext); n[args.slice(0, -1).join(" ")] = args; _eqNext = n; return }
        eqProc.command = [eqScript].concat(args)
        eqProc.running = true
    }

    function set(id, value) {
        if (id === "reduceMotion") run([dotfiles + "/scripts/dotfiles", "qs", "set", id, String(value)])   // (Puffy's own copy of it)
        if (["dnd", "reduceMotion", "assistant", "aiEngine", "aiGlow", "automations", "mascot", "omniOpen", "omniShare", "textFont", "musicStretch", "lockTime", "lockDate"].indexOf(id) >= 0) {
            if (dry) console.info("settings (dry): shared " + id + " " + value); else Shared.set(id, value)
            return
        }
        if (id === "design") { run([dotfiles + "/scripts/dotfiles", "design", value]); return }
        if (id === "aiModel") {
            const key = Shared.aiEngine === "magnitude" ? "aiModelMagnitude" : "aiModel"
            if (dry) console.info("settings (dry): shared " + key + " " + value); else Shared.set(key, value)
            return
        }
        if (id === "sounds") {
            if (dry) console.info("settings (dry): shared sounds " + value / 100)
            else { Shared.set("sounds", value / 100); Sounds.play("tap") }   // (so you hear how loud)
            return
        }
        if (id === "eq") { eq = Object.assign({}, eq, { on: value }); eqRun([value ? "on" : "off"]); return }
        if (id === "eqPreset") { if (value !== "custom") eqRun(["preset", value]); return }
        if (/^eq\d$/.test(id)) {
            const g = eq.gains.slice(); g[+id[2]] = value
            eq = Object.assign({}, eq, { gains: g })
            eqRun(["band", id[2], String(value)])
            return
        }
        if (id === "shell" && Shells.rework.indexOf(value) >= 0) { failed("That shell is being reworked: it can't be switched to for now"); return }
        if (id === "shell") { if (value !== Shells.running) run([dotfiles + "/scripts/shell", "switch", value], () => Shells.running = value); return }
        if (id === "screenTime") { screenTime = value; run([dotfiles + "/scripts/dotfiles", "screentime", value ? "on" : "off"]) }
        // (not Dial-E's copy of it: that one knows only Claude or not, and would set Ollama over Magnitude)
        if (id === "screenModel") { screenModel = value; run(["screenpilot", "backend", value]); return }
        if (!dry) P.Prefs.set(id, value)
    }
    property var _then: null
    property var _waiting: []   // (picked while the one before is still being set)
    function run(args, then) {
        if (dry) { console.info("settings (dry): " + JSON.stringify(args)); return }
        if (setter.running) { _waiting = _waiting.concat([[args, then]]); return }
        _then = then || null
        setter.command = args
        setter.running = true
    }

    Process {
        running: true
        command: [src.dotfiles + "/scripts/dotfiles", "screentime", "status"]
        stdout: StdioCollector { onStreamFinished: src.screenTime = text.trim() !== "off" }
    }
    Process {
        running: true
        command: ["screenpilot", "backend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) src.screenModel = text.trim() }
    }
    Process {
        id: aiProc
        running: true
        command: [src.dotfiles + "/scripts/dotfiles", "ask", "--models"]
        stdout: StdioCollector { onStreamFinished: { try { src.ai = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: eqProc
        running: true
        command: [src.eqScript]
        stdout: StdioCollector { onStreamFinished: { try { src.eq = JSON.parse(text) } catch (e) {} } }
        onExited: {
            const keys = Object.keys(src._eqNext)
            if (keys.length) {
                const n = Object.assign({}, src._eqNext), next = n[keys[0]]
                delete n[keys[0]]
                src._eqNext = n
                src.eqRun(next)
            } else if (command.length > 1) { command = [src.eqScript]; running = true }   // (read back what it became)
        }
    }
    Process {
        id: setter
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) src.failed(err.text.trim().split("\n")[0] || "That didn't take")
            else if (src._then) src._then()
            if (src._waiting.length) { const next = src._waiting[0]; src._waiting = src._waiting.slice(1); Qt.callLater(src.run, next[0], next[1]) }
        }
    }
}
