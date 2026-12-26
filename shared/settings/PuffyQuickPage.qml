import QtQuick
import QtQuick.Layouts
import QtCore
import Quickshell
import Quickshell.Io
import "puffy/theme" as PuffyTheme
import "schema.js" as S

// Puffy's Quick page, in the app's look: what its Settings tab doesn't hold. Its look as one
// choice (solid, translucent, liquid glass; windows have theirs on the Hyprland page), the wallpaper's
// transition (Puffy's wallpaper switcher keeps it in its QSettings, shared here), and its presets: a
// snapshot of its look, the wallpaper, its colours and the mode, to put back with one click.
Page {
    id: page
    signal failed(string text)
    signal go(string where)
    note: "Puffy's look in one choice, how its wallpapers come in, and presets of all of it. The wallpaper's colours are on the Theme page, for every shell."
    readonly property string omni: 'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; exec "$bin" "$@"'

    // the same QSettings Puffy's wallpaper switcher and presets use (shell.qml takes Puffy's identity)
    Settings {
        id: wallpaper
        category: "WallpaperSwitcher"
        property string currentWallpaper: ""
        property string awwwTransitionType: "wipe"
        property string awwwTransitionStep: "90"
        property string awwwTransitionAngle: "30"
    }
    Settings {
        id: store
        category: "ConfigurationPresets"
        property string savedPresetsJson: "[]"
    }
    readonly property var presets: { try { return JSON.parse(store.savedPresetsJson || "[]") } catch (e) { return [] } }

    // Puffy's variables as they are now (omniformis qs list), for the look and for a new preset
    property var vars: ({})
    Process {
        id: lister
        running: true
        command: ["sh", "-c", page.omni, "sh", "qs", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { page.vars = JSON.parse(text) } catch (e) {} } }
    }
    Process {
        id: runner
        stderr: StdioCollector { id: runErr }
        onExited: code => { if (code !== 0) page.failed(runErr.text.trim().split("\n")[0] || "That didn't take"); lister.running = true }
    }
    // the colours chosen on the Theme page, for a new preset: [scheme, source, colour]
    property var theme: []
    Process {
        running: page.visible
        command: [Quickshell.shellDir + "/../../scripts/theme-apply.sh", "get"]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); if (l.length > 3) page.theme = l.slice(0, 3) } }
    }
    // pairs of [ "qs" | "hypr", key, value ], one omniformis call each, in order
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    function setAll(pairs) {
        if (dry) { console.info("settings (dry): puffy " + JSON.stringify(pairs)); return }
        runner.exec(["sh", "-c", 'o=$1; shift; while [ $# -gt 2 ]; do sh -c "$o" sh "$1" set "$2" "$3" || exit 1; shift 3; done', "sh", page.omni]
            .concat([].concat.apply([], pairs.map(p => [p[0], p[1], String(p[2])]))))
    }

    readonly property string look: vars._liquidGlass ? "liquid" : vars._translucent ? "translucent" : "solid"
    function setLook(l) {
        // (translucent panels need Hyprland's blur; nothing here changes the windows)
        setAll([["qs", "_translucent", l === "translucent"], ["qs", "_liquidGlass", l === "liquid"]]
            .concat(l === "translucent" ? [["hypr", "blur_enabled", true]] : []))
    }

    // ── presets ──
    readonly property var snapshotKeys: ["animationDuration", "blurAmount", "overviewGridRows", "overviewGridColumns", "overviewScale",
        "gameLibraryRows", "gameLibraryColumns", "gameLibraryScale", "radiusAmount", "radiusSmall", "radiusMedium", "radiusLarge",
        "radiusExtraLarge", "spacingSmall", "spacingMedium", "spacingLarge", "paddingSmall", "paddingMedium", "paddingLarge",
        "wallpaperMaskEnabled", "wallpaperMaskScale", "wallpaperMaskShape", "wallpaperMaskColor", "wallpaperMaskOffsetX",
        "wallpaperMaskOffsetY", "clockShape", "clockShowTicks", "clockShowCenterDot", "panelStyle", "pillPosition", "clockPillMode",
        "mediaPlayerShape", "mediaPlayerArtScale", "gameMode", "desktopClockEnabled", "desktopCalenderEnabled",
        "desktopMediaPlayerEnabled", "desktopMediaPlayerAnchorExpandFix", "componentColors"]
    function savePreset() {
        const v = {}
        for (const k of snapshotKeys) if (k in vars) v[k] = vars[k]
        v.translucent = !!vars._translucent && !vars.gameMode
        v.liquidGlass = !!vars._liquidGlass && !vars.gameMode
        const list = presets.slice()
        list.push({ id: Date.now() + "-" + Math.random().toString(36).slice(2, 7), name: "Preset " + (list.length + 1),
                    timestamp: "Saved " + new Date().toLocaleString(Qt.locale(), "d MMM, hh:mm"), wallpaper: wallpaper.currentWallpaper,
                    theme: theme, colorMode: PuffyTheme.Theme.mode, variables: v })
        store.savedPresetsJson = JSON.stringify(list)
    }
    function applyPreset(p) {
        const pairs = []
        for (const k in p.variables || {}) {
            const val = p.variables[k]
            if (k === "translucent") { pairs.push(["qs", "_translucent", val]); if (val) pairs.push(["hypr", "blur_enabled", true]) }
            else if (k === "liquidGlass") pairs.push(["qs", "_liquidGlass", val])
            else if (k in vars) pairs.push(["qs", k, val])   // (one saved before a setting went would stop the rest)
        }
        if (pairs.length) setAll(pairs)
        // (a preset from before the Theme page had them holds only the scheme)
        const t = p.theme || (p.matugenScheme ? [p.matugenScheme, "saturation", ""] : [])
        const choices = t.length === 3 ? ["scheme", t[0], "source", t[1], "colour", t[2]] : []
        if (choices.length) theme = t
        const wp = String(p.wallpaper || "").replace(/^file:\/\//, "")
        if (wp) {
            wallpaper.currentWallpaper = wp
            Quickshell.execDetached([Quickshell.shellDir + "/../../scripts/wallpaper", wp, "--transition-type", wallpaper.awwwTransitionType || "wipe",
                "--transition-angle", wallpaper.awwwTransitionAngle || "30", "--transition-step", wallpaper.awwwTransitionStep || "90"])
            PuffyTheme.Theme.fromWallpaper(wp, p.colorMode || PuffyTheme.Theme.mode, choices)
        } else if (p.colorMode && p.colorMode !== PuffyTheme.Theme.mode) PuffyTheme.Theme.setMode(p.colorMode)
    }
    function removePreset(p) { store.savedPresetsJson = JSON.stringify(presets.filter(x => x.id !== p.id)) }

    Heading { text: "Look" }
    ListRow {
        label: "Shell style"
        help: "Puffy's panels: solid, translucent over Hyprland's blur, or liquid glass"
        under: ButtonGroup {
            model: [{ id: "solid", label: "Solid", icon: "layers_clear" }, { id: "translucent", label: "Translucent", icon: "layers" },
                    { id: "liquid", label: "Liquid glass", icon: "water_drop" }]
            current: page.look
            onPicked: id => page.setLook(id)
        }
    }
    ListRow {
        visible: page.look === "liquid"
        icon: "water_drop"
        label: "How the glass looks"
        help: "Its colour, blur, bend, light and shadow: on the All shells page, one glass for every shell"
        clickable: true
        onClicked: page.go("shells/settings/liquid glass")
        Icon { name: "chevron_right"; size: 24; color: Colors.on_surface_variant }
    }

    ListRow {
        icon: "desktop_windows"
        label: "Window style"
        help: "Windows have their own solid, translucent or liquid glass, on the Hyprland page"
        clickable: true
        onClicked: page.go("hyprland/settings/window design")
        Icon { name: "chevron_right"; size: 24; color: Colors.on_surface_variant }
    }

    Heading { text: "Wallpaper" }
    readonly property var transitions: ["none", "fade", "wipe", "wave", "grow"]
    function pretty(s) { return S.pretty(s.replace("scheme-", "")) }
    ListRow {
        label: "Transition"
        help: "How a new wallpaper comes in (awww)"
        Button {
            id: transitionBtn
            variant: "text"
            text: page.pretty(wallpaper.awwwTransitionType)
            onClicked: page.menu.open(transitionBtn, page.transitions, page.transitions.map(page.pretty), wallpaper.awwwTransitionType,
                v => wallpaper.awwwTransitionType = v)
        }
    }

    Heading { text: "Presets" }
    Repeater {
        model: page.presets
        ListRow {
            required property var modelData
            icon: "bookmark"
            label: modelData.name || "Preset"
            help: [modelData.timestamp, modelData.colorMode, String(modelData.wallpaper || "").split("/").pop()].filter(x => x).join("   ·   ")
            clickable: true
            onClicked: page.applyPreset(modelData)
            Button { text: "Apply"; variant: "tonal"; size: "xs"; onClicked: page.applyPreset(modelData) }
            IconButton { icon: "delete"; tip: "Delete it"; onClicked: page.removePreset(modelData) }
        }
    }
    Txt {
        visible: page.presets.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "None saved yet"
        color: Colors.on_surface_variant
    }
    Button {
        Layout.topMargin: 8
        text: "Save the current look as a preset"
        icon: "bookmark_add"
        onClicked: page.savePreset()
    }
}
