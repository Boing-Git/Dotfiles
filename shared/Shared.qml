pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The settings every shell shares (Settings app → All shells), kept in one file for all of them:
// $XDG_STATE_HOME/dotfiles-shared.json. Each shell follows it live and any of them may change one,
// so switching shells never changes a setting.
//   Shared.dnd   Shared.set("dnd", true)
Singleton {
    readonly property bool dnd: store.dnd                     // Do not disturb: notifications wait, unless urgent
    readonly property bool filming: store.filming             // Guide's video is being filmed: your networks' and devices' names aren't shown
    readonly property string textFont: store.textFont         // every shell's words
    readonly property real musicStretch: store.musicStretch   // how far the music stretches album art
    // the surfaces, "solid", "translucent" (frosted by Hyprland) or "liquid" (glass that bends what's behind it): every
    // shell's own, and the desktop widgets'. Picking the shell's (setStyle) sets the widgets' too; theirs can be changed after
    readonly property string shellStyle: store.shellStyle
    readonly property string widgetStyle: store.widgetStyle
    function setStyle(style) { store.shellStyle = style; store.widgetStyle = style }
    // liquid glass, in every shell that has it (Droplet's Glass.qml, Dial-E's LiquidGlass, Puffy's GlassBody), each 0..1:
    // how much of the surface's colour is in it, how blurred what's behind is, how far the rim bends it
    readonly property real glassTint: store.glassTint
    readonly property real glassFrost: store.glassFrost
    readonly property real glassBend: store.glassBend
    // and the finer ones, Dial-E's and Puffy's (what each does: Settings app → All shells)
    readonly property string glassSees: store.glassSees                 // what's behind it: "wallpaper", "windows" (a still of them too), "live"
    readonly property real glassOpacity: store.glassOpacity
    readonly property real glassBrightness: store.glassBrightness       // -0.5..0.5
    readonly property real glassSaturation: store.glassSaturation       // -1..1
    readonly property real glassCool: store.glassCool
    readonly property real glassDepth: store.glassDepth                 // px
    readonly property string glassBevel: store.glassBevel               // "pill" (bends at the rim), "dome" (magnifies)
    readonly property real glassEdge: store.glassEdge
    readonly property real glassSpecular: store.glassSpecular
    readonly property real glassFresnel: store.glassFresnel             // 0..2
    readonly property real glassChroma: store.glassChroma               // 0..0.3
    readonly property real glassDistortion: store.glassDistortion
    readonly property real glassShadow: store.glassShadow
    readonly property real glassShadowSpread: store.glassShadowSpread   // px
    readonly property real glassShadowDrop: store.glassShadowDrop       // px
    // how light what's seen through glass may be for words in `ink` to read on it (4.5:1): the least and
    // the most (shaders/tinted.glsl)
    function glassLight(ink) {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        const l = 0.2126 * f(ink.r) + 0.7152 * f(ink.g) + 0.0722 * f(ink.b)
        return l > 0.18 ? Qt.vector2d(0, (l + 0.05) / 4.6 - 0.05) : Qt.vector2d(Math.min(0.95, (l + 0.05) * 4.6 - 0.05), 1)
    }
    readonly property string wallpaperTransition: store.wallpaperTransition   // how a new wallpaper comes in (awww's; Looks.qml)
    readonly property bool reduceMotion: store.reduceMotion   // nothing bounces, spins or drifts (SpringValue, each shell's loops)
    readonly property real sounds: store.sounds               // how loud an action's sound is, 0..1 (Sounds.qml)
    readonly property bool assistant: store.assistant         // Ask the AI
    readonly property string aiGlow: store.aiGlow             // the light round the AI at work (AiGlow.qml): "theme", "google", "off"
    readonly property string aiEngine: store.aiEngine         // what runs the local AI: "ollama", "magnitude" (scripts/parts/ask.py reads these three)
    readonly property string aiModel: store.aiModel           // its model on Ollama ("": ask.py's own)
    readonly property string aiModelMagnitude: store.aiModelMagnitude   // and on Magnitude ("": the first it has)
    readonly property bool automations: store.automations
    readonly property bool mascot: store.mascot
    readonly property bool omniOpen: store.omniOpen           // OmniAction (Super + X) offers Open, Open with, Satty
    readonly property bool omniShare: store.omniShare         // and Share (scripts/parts/omniaction.py reads both)
    readonly property string lockTime: store.lockTime         // the lock screen's time: "12" (1:05), "12ap" (1:05 PM), "24" (13:05), "off"
    readonly property string lockDate: store.lockDate         // and its date: "long" (Wednesday 16 December), "short" (Wed 16 Dec), "numbers" (16/12/2026), "off"
    // the lock screen's time and date, as set ("" when off)
    // (h only counts to 12 beside an AP, so "12" takes it off afterwards)
    function lockTimeText(d) { const f = { "12": "h:mm AP", "12ap": "h:mm AP", "24": "HH:mm" }[lockTime], t = f ? Qt.formatTime(d, f) : ""; return lockTime === "12" ? t.split(" ")[0] : t }
    function lockDateText(d) { const f = { long: "dddd d MMMM", short: "ddd d MMM", numbers: "d/M/yyyy" }[lockDate]; return f ? Qt.formatDate(d, f) : "" }

    function set(key, value) { store[key] = value }

    // What Qt can draw for a wallpaper at `path`: the file, or for a HEIC / HEIF / WebP (which Qt
    // can't read as it comes) the PNG scripts/wallpaper makes of it (`wallpaper readable`), the same in every picker
    readonly property string heicDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/wallpaper-heic"
    function picture(path) { return /\.(hei[cf]|webp)$/i.test(path) ? heicDir + path + ".png" : path }

    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-shared.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: store
            property bool dnd: false
            property bool filming: false
            property string textFont: "Google Sans Flex"
            property real musicStretch: 0.3
            property string shellStyle: "translucent"
            property string widgetStyle: "translucent"
            property real glassTint: 0.35
            property real glassFrost: 0.35
            property real glassBend: 0.6
            property string glassSees: "windows"
            property real glassOpacity: 1
            property real glassBrightness: -0.06
            property real glassSaturation: 0
            property real glassCool: 0
            property real glassDepth: 20
            property string glassBevel: "pill"
            property real glassEdge: 0.5
            property real glassSpecular: 0.3
            property real glassFresnel: 0.4
            property real glassChroma: 0.01
            property real glassDistortion: 0
            property real glassShadow: 0.1
            property real glassShadowSpread: 14
            property real glassShadowDrop: 2
            property string wallpaperTransition: "wipe"
            property bool reduceMotion: false
            property real sounds: 0.5
            property bool assistant: true
            property string aiGlow: "theme"
            property string aiEngine: "ollama"
            property string aiModel: ""
            property string aiModelMagnitude: ""
            property bool automations: true
            property bool mascot: true
            property bool omniOpen: true
            property bool omniShare: true
            property string lockTime: "12"
            property string lockDate: "long"
        }
    }
}
