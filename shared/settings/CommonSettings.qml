import QtQuick
import Quickshell
import Quickshell.Io
import "dial-e/primitive" as P
import "dial-e/primitive/m3shapes.js" as M3
import "dial-e/screenshot" as Shot
import "schema.js" as S

// What every shell shares, on one page: which shell runs (scripts/shell switch; this window stays
// open through it), Screen time (scripts/parts/screentime.py on | off) and the screen AI's model
// (freehand backend local | magnitude | claude). Each shell reads those two from the same place; Dial-E's
// copy in its Prefs is set too, so its Screen time tile follows at once. The rest every shell
// reads from Shared.qml (Do not disturb, the AI, the text font…). And the equalizer
// (scripts/equalizer: five bands in front of all the sound, whichever shell runs). And the screenshot
// tool's (../screenshot), which every shell opens.
Item {
    id: src
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string error: ""
    // the shell being switched to: shown as picked at once (it takes a moment to start), until it runs or didn't
    property string switching: ""
    property bool screenTime: true
    property string screenModel: "local"
    signal failed(string text)
    signal go(string where)

    // (its settings are taken from a live copy of their file: Advanced.qml)
    Shot.ScreenshotSettings {}
    readonly property var shotItems: { P.Advanced.revision; return S.advancedItems(P.Advanced, P.Advanced.files.find(f => f.type === "ScreenshotSettings"), "Screenshot", Object.keys(M3.paths)) }

    readonly property var items: [
        { id: "shell", group: "Shell", label: "Shell", help: switching ? "Switching…" : "The shell that runs now. Pick another to switch to it (this window stays open).", type: "choice",
          value: switching || Shells.running || "dial-e", options: ["dial-e", "puffy", "droplet", "spotlight"],
          optionLabels: ["Dial-E", "Puffy", "Droplet", "Spotlight"].map((l, i) => Shells.rework.indexOf(["dial-e", "puffy", "droplet", "spotlight"][i]) >= 0 ? l + " (rework)" : l) },
        { id: "shellStyle", group: "Style", label: "Shell style", help: "What every shell's panels, dials and drops are made of. Picking one sets the widgets to it too. Translucent turns on Hyprland's blur. Windows have their own style (Hyprland → Window design).", type: "choice",
          value: Shared.shellStyle, default: "translucent", options: ["solid", "translucent", "liquid"], optionLabels: ["Solid", "Translucent", "Liquid glass"] },
        { id: "widgetStyle", group: "Style", label: "Widget style", help: "What the desktop widgets are made of, if not the same as the shell.", type: "choice",
          value: Shared.widgetStyle, default: "translucent", options: ["solid", "translucent", "liquid"], optionLabels: ["Solid", "Translucent", "Liquid glass"] },
        { id: "screenTime", group: "Every shell", label: "Screen time", help: "Counts how long each app is used: for the Screen time tab, and the order of Droplet's apps. Off stops the counting.", type: "bool", value: screenTime },
        { id: "screenModel", group: "Every shell", label: "Screen AI model", help: "What Free Hand (Super + Shift + A) sees the screen with. Ollama and Magnitude keep everything on this computer; Magnitude is for a model bigger than the graphics card, and needs one that can see. Claude sends its screenshots to Anthropic.", type: "choice",
          value: screenModel, default: "local", options: ["local", "magnitude", "claude"], optionLabels: ["Ollama", "Magnitude", "Claude"] },
        { id: "dnd", group: "Every shell", label: "Do not disturb", help: "New notifications don't pop out: they wait in the control centre.", type: "bool", value: Shared.dnd, default: false },
        { id: "assistant", group: "Every shell", label: "Ask the AI", help: "The AI in every shell (Super + A): ask it a question, or for a change such as “bigger gaps”.", type: "bool", value: Shared.assistant, default: true },
        { id: "aiEngine", group: "Every shell", label: "AI engine", help: (Shared.aiEngine === "magnitude" ? "Magnitude shares the graphics card with Ollama. Games short of memory? On NixOS set services.dotfiles-magnitude.vramReserve = \"4G\""
              : "What runs the local AI. Magnitude spreads a model over the graphics card, the memory and the SSD, so one bigger than the card still runs, only slower (docs/assistant.md says how to get it).") + (ai.why && !ai.download ? "\n" + ai.why : ""), type: "choice",
          value: Shared.aiEngine, default: "ollama", options: ["ollama", "magnitude"], optionLabels: ["Ollama", "Magnitude"] },
        // (only while Magnitude's first model downloads)
        { id: "aiDownload", group: "Every shell", label: ai.download === "paused" ? "Resume the download" : "Pause the download", help: (ai.why || "").replace(/ (Wait, or|Resume it in) .*/, "") + "\nShutting down is safe: it goes on by itself. Keep the drive it's on plugged in, and don't cancel it in Magnitude: that deletes what you have.", type: "link", icon: ai.download === "paused" ? "play_arrow" : "pause" },
        { id: "aiModel", group: "Every shell", label: "AI model", help: "The model that answers, of those " + (Shared.aiEngine === "magnitude" ? "Magnitude" : "Ollama") + " has. A larger one follows long requests better and takes longer." + (Shared.aiEngine === "magnitude" ? " On NixOS Magnitude itself follows its latest version." : ""), type: "choice", menu: true,
          value: aiPick, default: "", options: aiModels, optionLabels: aiModels.map(m => m || (Shared.aiEngine === "magnitude" ? "The first it has" : "qwen3:8b (standard)")) },
        { id: "aiChats", group: "Every shell", label: "Your chats with the AI", help: "Go on with one, or delete them. They are kept on this computer only.", type: "link" },
        { id: "aiGlow", group: "Every shell", label: "AI glow", help: "A light runs round whatever the AI is working in, with dots in its colours inside, and goes out with its answer.", type: "choice", value: Shared.aiGlow, default: "theme",
          options: ["theme", "google", "off"], optionLabels: ["Theme colours", "Google colours", "Off"] },
        { id: "automations", group: "Every shell", label: "Automations", help: "Runs of steps you keep (open Steam and Spotify, play…), in every shell. Ask the AI to make one.", type: "bool", value: Shared.automations, default: true },
        { id: "mascot", group: "Every shell", label: "Mascot", help: "Each shell's mascot, hiding in plain sight.", type: "bool", value: Shared.mascot, default: true },
        { id: "lockTime", group: "Lock screen", label: "Time", help: "The time on every shell's lock screen. Dial-E shows it as its ring of beads, so this one is Droplet's, Puffy's and Spotlight's.", type: "choice",
          value: Shared.lockTime, default: "12", options: ["12", "12ap", "24", "off"], optionLabels: ["1:05", "1:05 PM", "13:05", "Off"] },
        { id: "lockDate", group: "Lock screen", label: "Date", help: "The date on every shell's lock screen.", type: "choice",
          value: Shared.lockDate, default: "long", options: ["long", "short", "numbers", "off"], optionLabels: ["dddd d MMMM", "ddd d MMM", "dd/MM/yyyy"].map(f => Qt.locale("en_GB").toString(new Date(), f)).concat(["Off"]) },
        { id: "omniOpen", group: "OmniAction (Super + X)", label: "Open", help: "The copied file's menu offers Open, Open with and Annotate in Satty.", type: "bool", value: Shared.omniOpen, default: true },
        { id: "omniShare", group: "OmniAction (Super + X)", label: "Share", help: "The copied file's menu offers Share: LocalSend to a phone on this Wi-Fi, Telegram, KDE Connect, or an upload link (that one puts the file on 0x0.st, for anyone with the link).", type: "bool", value: Shared.omniShare, default: true },
        { id: "reduceMotion", group: "Look", label: "Reduce motion", help: "Nothing bounces, spins or drifts in any shell: it settles straight into place. Windows have their own switch (Hyprland → Animations).", type: "bool", value: Shared.reduceMotion, default: false },
        { id: "textFont", group: "Look", label: "Text font", help: "The font of every shell's words.", type: "choice", value: Shared.textFont, default: "Google Sans Flex",
          options: ["Google Sans Flex", "Inter"], optionLabels: ["Google Sans Flex", "Inter"] },
        { id: "musicStretch", group: "Look", label: "Music stretch", help: "How far the loudest music stretches the album art in every shell (the highest pitch at 12 o'clock, the lowest at 6). 0: the music leaves it still.", type: "number",
          value: Shared.musicStretch, default: 0.3, min: 0, max: 0.6, step: 0.05, decimals: 2 },
        { id: "glassTint", group: "Liquid glass", label: "Glass colour", help: "How much of a surface's own colour is in the glass, in every shell (Shell style or Widget style: Liquid glass). 0: clear.", type: "number",
          value: Shared.glassTint, default: 0.35, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassFrost", group: "Liquid glass", label: "Glass blur", help: "How blurred what you see through the glass is. 0: sharp.", type: "number",
          value: Shared.glassFrost, default: 0.35, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassBend", group: "Liquid glass", label: "Glass bend", help: "How far the rim bends what's behind it.", type: "number",
          value: Shared.glassBend, default: 0.6, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        // the finer ones (Droplet's glass is one body of its own: it follows the three above)
        { id: "glassSees", group: "Liquid glass of Dial-E and Puffy", label: "Sees", help: "What the glass bends. Wallpaper: only that. Snapshot: the windows too, a picture taken again as they change. Live: the windows as they move, video too, while something is open (costs the most).", type: "choice",
          value: Shared.glassSees, default: "windows", options: ["wallpaper", "windows", "live"], optionLabels: ["Wallpaper", "Snapshot", "Live"] },
        { id: "glassOpacity", group: "Liquid glass of Dial-E and Puffy", label: "Glass opacity", help: "How much the glass covers what is really behind it. Below 1 the windows show through it as they are.", type: "number",
          value: Shared.glassOpacity, default: 1, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassBrightness", group: "Liquid glass of Dial-E and Puffy", label: "Glass brightness", help: "Darker or lighter, what is seen through the glass. -0.3: dark glass.", type: "number",
          value: Shared.glassBrightness, default: -0.06, min: -0.5, max: 0.5, step: 0.01, decimals: 2 },
        { id: "glassSaturation", group: "Liquid glass of Dial-E and Puffy", label: "Glass saturation", help: "The colour of what is seen through the glass. -1: grey, 0: as it is, 1: vivid.", type: "number",
          value: Shared.glassSaturation, default: 0, min: -1, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassCool", group: "Liquid glass of Dial-E and Puffy", label: "Cool tint", help: "A cool blue cast, like thick glass.", type: "number",
          value: Shared.glassCool, default: 0, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassBevel", group: "Liquid glass of Dial-E and Puffy", label: "Bevel", help: "Pill: curved on both faces, bending most at the rim. Dome: flat underneath, magnifying like a lens.", type: "choice",
          value: Shared.glassBevel, default: "pill", options: ["pill", "dome"], optionLabels: ["Pill", "Dome"] },
        { id: "glassDepth", group: "Liquid glass of Dial-E and Puffy", label: "Bevel depth", help: "How far in from the edge the rim curves: a deep bevel bends more of the glass.", type: "number",
          value: Shared.glassDepth, default: 20, min: 1, max: 100, step: 1, decimals: 0, unit: "px" },
        { id: "glassEdge", group: "Liquid glass of Dial-E and Puffy", label: "Edge light", help: "The glow along the rim and the thin line just inside the edge.", type: "number",
          value: Shared.glassEdge, default: 0.5, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassSpecular", group: "Liquid glass of Dial-E and Puffy", label: "Shine", help: "Specular highlights: four lights on the curve of the rim.", type: "number",
          value: Shared.glassSpecular, default: 0.3, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassFresnel", group: "Liquid glass of Dial-E and Puffy", label: "Rim whitening", help: "Fresnel: how white the glass turns where it curves away from you.", type: "number",
          value: Shared.glassFresnel, default: 0.4, min: 0, max: 2, step: 0.05, decimals: 2 },
        { id: "glassChroma", group: "Liquid glass of Dial-E and Puffy", label: "Rainbow fringes", help: "Chromatic aberration: the colours come apart where the glass bends most.", type: "number",
          value: Shared.glassChroma, default: 0.01, min: 0, max: 0.3, step: 0.005, decimals: 3 },
        { id: "glassDistortion", group: "Liquid glass of Dial-E and Puffy", label: "Grain", help: "Distortion: unevenness in the glass, as if made by hand. 0: flawless.", type: "number",
          value: Shared.glassDistortion, default: 0, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassShadow", group: "Liquid glass of Dial-E and Puffy", label: "Glass shadow", help: "How dark the shadow round the glass is. 0: none.", type: "number",
          value: Shared.glassShadow, default: 0.1, min: 0, max: 1, step: 0.05, decimals: 2, percent: true },
        { id: "glassShadowSpread", group: "Liquid glass of Dial-E and Puffy", label: "Shadow spread", help: "How far the glass's shadow reaches.", type: "number",
          value: Shared.glassShadowSpread, default: 14, min: 0, max: 40, step: 1, decimals: 0, unit: "px" },
        { id: "glassShadowDrop", group: "Liquid glass of Dial-E and Puffy", label: "Shadow drop", help: "How far down the glass's shadow falls (below 0: up).", type: "number",
          value: Shared.glassShadowDrop, default: 2, min: -20, max: 20, step: 1, decimals: 0, unit: "px" },
        { id: "sounds", group: "Sound", label: "Action sounds", help: "How loud Dial-E, Droplet, Spotlight and these windows answer what you do: open, pick, switch, drop, throw away, lock, take a screenshot. A notification sounds too. 0: silent.", type: "number",
          value: Math.round(Shared.sounds * 100), default: 50, min: 0, max: 100, step: 5, unit: "%" },
        { id: "eq", group: "Equalizer", label: "Equalizer", help: "Five bands in front of all the sound, on whichever output plays it. Off: the sound as it comes.", type: "bool", value: eq.on },
        { id: "eqPreset", group: "Equalizer", needs: "eq", label: "Preset", help: "Sets the five bands below; moving one of them makes it Custom.", type: "choice", value: eq.preset,
          options: ["flat", "bass", "treble", "vocal", "loudness", "custom"], optionLabels: ["Flat", "Bass", "Treble", "Vocal", "Loudness", "Custom"] }
    ].concat(["Bass · 60 Hz", "Low mids · 230 Hz", "Mids · 910 Hz", "Upper mids · 3.6 kHz", "Treble · 14 kHz"].map((label, i) => (
        { id: "eq" + i, group: "Equalizer", needs: "eq", label: label, help: "How much louder (or quieter) this band is.", type: "number", unit: " dB",
          value: eq.gains[i] || 0, default: 0, min: -12, max: 12, step: 1, decimals: 0 }))).filter(i => i.id !== "aiDownload" || !!ai.download).concat(shotItems)

    // the local AI's engine as it is now: the models it has, and why it can't answer, if so
    // (`omniformis ask --models`, again after each change)
    property var ai: ({ models: [], why: "" })
    readonly property string aiPick: Shared.aiEngine === "magnitude" ? Shared.aiModelMagnitude : Shared.aiModel
    readonly property var aiModels: [""].concat(ai.models, aiPick && ai.models.indexOf(aiPick) < 0 ? [aiPick] : [])
    onAiPickChanged: aiSoon.restart()
    Connections {
        target: Shared
        function onAiEngineChanged() { src.ai = { models: [], why: "" }; aiSoon.restart() }
    }
    // Magnitude is picking its first model or downloading it: how far it is, every few seconds
    Timer { interval: 4000; repeat: true; running: !!src.ai.busy; onTriggered: aiProc.running = true }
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
        if (id === "aiChats") { go("shells/chats"); return }
        if (id.indexOf("advanced/") === 0) {
            const wrong = dry ? "" : S.setAdvanced(P.Advanced, id, value)
            if (wrong) failed(wrong)
            return
        }
        if (id === "aiDownload") { run([dotfiles + "/scripts/dotfiles", "ask", ai.download === "paused" ? "--setup" : "--pause"], () => aiSoon.restart()); return }
        if (id === "reduceMotion") run([dotfiles + "/scripts/dotfiles", "qs", "set", id, String(value)])   // (Puffy's own copy of it)
        if (id === "shellStyle" || id === "widgetStyle") {
            if (dry) { console.info("settings (dry): shared " + id + " " + value); return }
            if (id === "shellStyle") Shared.setStyle(value); else Shared.set(id, value)
            if (value === "translucent") run([dotfiles + "/scripts/dotfiles", "hypr", "set", "blur_enabled", "true"])
            return
        }
        if (/^glass/.test(id) || ["dnd", "reduceMotion", "assistant", "aiEngine", "aiGlow", "automations", "mascot", "omniOpen", "omniShare", "textFont", "musicStretch", "lockTime", "lockDate"].indexOf(id) >= 0) {
            if (dry) console.info("settings (dry): shared " + id + " " + value); else Shared.set(id, value)
            if (id === "aiEngine" && value === "magnitude") aiSetup.restart()
            return
        }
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
        if (id === "shell") { switchTo(value); return }
        if (id === "screenTime") { screenTime = value; run([dotfiles + "/scripts/dotfiles", "screentime", value ? "on" : "off"]) }
        // (not Dial-E's copy of it: that one knows only Claude or not, and would set Ollama over Magnitude)
        if (id === "screenModel") { screenModel = value; run(["freehand", "backend", value]); return }
        if (!dry) P.Prefs.set(id, value)
    }
    // (always asked for, also of the one that seems to run: it may have been switched elsewhere since)
    function switchTo(shell) {
        if (dry) { console.info("settings (dry): shell switch " + shell); return }
        if (switcher.running) return
        switching = shell
        switcher.command = [dotfiles + "/scripts/shell", "switch", shell]
        switcher.running = true
    }
    Process {
        id: switcher
        stderr: StdioCollector { id: whyNot }
        onExited: code => {
            if (code === 0) Shells.running = src.switching
            else { src.failed(whyNot.text.trim().split("\n").pop() || "It didn't start"); Shells.look() }
            src.switching = ""
        }
    }
    property var _then: null

    // what was asked for while another command ran, in order (a running Process takes no new command)
    property var _waiting: []
    function run(args, then) {
        if (dry) { console.info("settings (dry): " + JSON.stringify(args)); return }
        if (setter.running) { _waiting = _waiting.concat([{ args: args, then: then }]); return }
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
        command: ["freehand", "backend"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) src.screenModel = text.trim() }
    }
    Process {
        id: aiProc
        running: true
        command: [src.dotfiles + "/scripts/dotfiles", "ask", "--models"]
        stdout: StdioCollector { onStreamFinished: { try { src.ai = JSON.parse(text) } catch (e) {} } }
    }
    // its first model, picked and downloaded by itself if it has none (scripts/parts/magnitude.py)
    Timer { id: aiSetup; interval: 600; onTriggered: src.run([src.dotfiles + "/scripts/dotfiles", "ask", "--setup"], () => aiSoon.restart()) }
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
            if (running || !src._waiting.length) return
            const next = src._waiting[0]
            src._waiting = src._waiting.slice(1)
            src.run(next.args, next.then)
        }
    }
}
