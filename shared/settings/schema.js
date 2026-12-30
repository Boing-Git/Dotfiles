.pragma library

// What the settings pages show, and how. Every source's settings come out in one shape, the one
// SettingsList draws:
//   { id, label, help, group, type: "bool" | "choice" | "number" | "text", value, default,
//     options, optionLabels, min, max, step, decimals, unit }
// Hyprland's come from omniformis (hypr list --json), Puffy's from omniformis (qs list --json),
// Dial-E's from the shell itself (prefs listJson); the apps' (WezTerm, cava, btop, fastfetch,
// Starship) are read out of their files here and written back in place, one value at a time,
// every other line as it was.

function pretty(id) {
    const s = String(id).replace(/_/g, " ").replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/\s+/g, " ").trim().toLowerCase()
    return s.charAt(0).toUpperCase() + s.slice(1)
}
function decimalsOf(step) { const s = String(step); return s.indexOf(".") < 0 ? 0 : s.length - s.indexOf(".") - 1 }
function ranged(item, r) {
    if (!r) return item
    item.min = r[0]; item.max = r[1]; item.step = r[2]; item.decimals = decimalsOf(r[2])
    if (r[3] === "%") item.percent = true       // (a share, 0 to 1, shown as a percentage)
    else if (r[3]) item.unit = r[3]
    return item
}

// ── what shows ── as in Figma's panel: a setting that does nothing right now isn't there (it slides in under what
// it hangs on), and the ones for fine tuning lie behind one "More" row in their group, never deeper than that
const FINE = new Set([
    "SysInfo", "LowSpec", "allow_tearing", "resize_on_border", "kb_options", "follow_mouse", "MM", "SM", "TM", "QM", "rounding_power",
    "enableSingleWindowGaps", "enableSpecialWorkspaceGaps", "shadow_render_power", "blur_passes", "blur_vibrancy",
    "allow_session_lock_restore", "disable_hyprland_logo", "force_default_wallpaper", "xwayland_force_zero_scaling", "xwayland_use_nearest_neighbor",
    "blurAmount", "componentColors", "componentOpacity", "fontBaselineEnabled", "fontGrading", "fontItalic", "radiusSmall", "flickDeceleration", "maximumFlickVelocity",
    "paddingLarge", "paddingMedium", "paddingSmall", "spacingLarge", "spacingMedium", "spacingSmall", "wallpaperMaskOffsetX", "wallpaperMaskOffsetY",
    "clockHandThickness", "clockSecondHandStyle", "clockShowCenterDot", "clockShowTicks", "mediaPlayerArtOffsetX", "mediaPlayerArtOffsetY", "mediaPlayerLyricsAutoScroll", "mediaPlayerWaveThickness",
    "desktopAudioVisualizerLineDirection", "desktopAudioVisualizerLineMirror", "desktopAudioVisualizerLineThickness", "desktopAudioVisualizerRadius", "desktopAudioVisualizerShapeSize", "desktopAudioVisualizerSpacing",
    "glassSaturation", "glassCool", "glassBevel", "glassDepth", "glassEdge", "glassSpecular", "glassFresnel", "glassChroma", "glassDistortion", "glassShadow", "glassShadowSpread", "glassShadowDrop"
])
function isFine(it, byId) {
    if (FINE.has(it.id) || /^advanced\/|Anchor/.test(it.id)) return true
    const n = it.needs && byId[it.needs]
    return !!n && n.group === it.group && isFine(n, byId)
}
// does what it hangs on (`needs`: a switch; with `needsValue`, a choice at that or one of those) let it do something
function applies(it, byId) {
    if (!it) return false
    const n = it.needs && byId[it.needs]
    return !n || !n.off && (it.needsValue !== undefined ? [].concat(it.needsValue).indexOf(n.value) >= 0 : !!n.value) && applies(n, byId)
}
function atDefault(it) { return it.default === undefined || JSON.stringify(it.value) === JSON.stringify(it.default) }
// each group's ids, everything after what it hangs on: { group: { front, back } }, `back` behind More (one alone isn't worth a row)
function shelves(items) {
    const out = {}, byId = {}
    for (const i of items) { (out[i.group] = out[i.group] || []).push(i); byId[i.id] = i }
    for (const g in out) {
        const all = out[g], ids = []
        const add = i => { ids.push(i.id); for (const k of all) if (k.needs === i.id) add(k) }
        for (const i of all) if (!all.some(k => k.id === i.needs)) add(i)
        const back = ids.filter(id => isFine(byId[id], byId))
        out[g] = back.length < 2 ? { front: ids, back: [] } : { front: ids.filter(id => back.indexOf(id) < 0), back: back }
    }
    return out
}
// the More row's words: what is in there now, and how many of them were changed
function moreRow(group, shelf, byId) {
    const all = shelf.back.map(id => byId[id]).filter(i => i), now = all.filter(i => applies(i, byId))
    const there = now.length ? now : all        // (its words stay while it closes)
    const names = there.slice(0, 4).map(i => i.label).join(", "), changed = there.filter(i => !atDefault(i)).length
    return { id: "more:" + group, type: "more", empty: !now.length, group: group, key: group + "|" + shelf.back[0], help: names + (there.length > 4 ? " and " + (there.length - 4) + " more" : ""),
             label: (shelf.front.length ? "More" : there.length + (there.length === 1 ? " setting" : " settings")) + (changed ? "  ·  " + changed + " changed" : "") }
}

// ── Hyprland ──
const HYPR_RANGES = {
    gaps_in: [0, 50, 1, "px"], gaps_out: [0, 100, 1, "px"], singleWindowGapsOut: [0, 100, 1, "px"], border_size: [0, 20, 1, "px"],
    rounding: [0, 50, 1, "px"], rounding_power: [1, 10, 0.5], windowOpacity: [0, 1, 0.05, "%"], inactive_opacity: [0, 1, 0.05, "%"],
    shadow_range: [0, 100, 1, "px"], shadow_render_power: [1, 4, 1], blur_size: [0, 20, 1], blur_passes: [0, 10, 1],
    blur_vibrancy: [0, 1, 0.05, "%"], gesture_fingers: [3, 5, 1], env_xcursor_size: [16, 64, 2, "px"], env_hyprcursor_size: [16, 64, 2, "px"],
    sensitivity: [-1, 1, 0.05], MasterSize: [0.1, 0.9, 0.05, "%"], ScrollingColumnWidth: [0.1, 1, 0.05, "%"], env_qt_scale_factor: [0.5, 3, 0.25, "×"]
}
const HYPR_CHOICES = {
    vrr: { options: [0, 1, 2], labels: ["Off", "On", "Fullscreen"] },
    follow_mouse: { options: [0, 1, 2, 3], labels: ["Off", "Always", "Loose", "Separate"] },
    force_default_wallpaper: { options: [-1, 0, 1, 2], labels: ["Random", "Off", "1", "2"] },
    gesture_direction: { options: ["vertical", "horizontal", "both", "all", "none"] },
    KeyboardLayout: { options: ["us", "us(colemak_dh)", "us(colemak_dh_ortho)", "us(colemak)", "us(dvorak)", "us(workman)", "gb", "de", "fr", "es", "us(colemak_dh),us"],
        labels: ["QWERTY (US)", "Colemak-DH", "Colemak-DH, straight columns", "Colemak", "Dvorak", "Workman", "QWERTY (UK)", "German", "French", "Spanish", "Colemak-DH + QWERTY"] },
    LowSpec: { options: ["auto", "on", "off"] },
    AnimateStyle: { options: ["expressive", "spring", "jelly", "flyingcards", "snappy", "cinematic", "minimal", "fluid", "aggressive", "elegant", "playful", "elastic", "swift", "relaxed", "slipstream", "standard", "fluent", "custom", "none"],
        labels: ["Expressive", "Spring", "Jelly", "Flying cards", "Snappy", "Cinematic", "Minimal", "Fluid", "Aggressive", "Elegant", "Playful", "Elastic", "Swift", "Relaxed", "Slipstream", "Standard", "Fluent", "Custom", "None"] },
    windowStyle: { options: ["solid", "translucent", "liquid"], labels: ["Solid", "Translucent", "Liquid glass"] }
}
const HYPR_LABELS = {
    MM: "Main modifier", SM: "Second modifier", TM: "Third modifier", QM: "Fourth modifier",
    AnimateStyle: "Style", SysInfo: "System info app", Term: "Terminal", kb_options: "Keyboard options",
    Editor: "Code editor", Files: "File manager", KeyboardLayout: "Keyboard layout", VimKeysInPlace: "Vim keys stay in place", LowSpec: "Low-spec mode", GameMode: "Game mode", vrr: "Variable refresh rate",
    env_qt_scale_factor: "Qt scale factor", env_xcursor_size: "X cursor size", env_hyprcursor_size: "Hyprland cursor size",
    groupBar: "Group bar", vimkeys: "Vim keys", windowOpacity: "Active window opacity", inactive_opacity: "Other windows' opacity", windowStyle: "Window style",
    liquidGlassPreset: "Glass", xwayland_force_zero_scaling: "XWayland: no scaling",
    xwayland_use_nearest_neighbor: "XWayland: nearest-neighbour scaling", allow_session_lock_restore: "Restore the lock after a crash",
    session_lock_xray: "Lock grows over the desktop", disable_hyprland_logo: "Hide Hyprland's logo",
    enableSingleWindowGaps: "Gaps round a single window", enableSpecialWorkspaceGaps: "Gaps on the special workspace",
    singleWindowGapsOut: "Single window's outer gap", touchpad_natural_scroll: "Touchpad natural scroll",
    gaps_in: "Gap between windows", gaps_out: "Gap at the screen's edge", border_size: "Border width", rounding: "Corner radius", rounding_power: "Corner curve",
    shadow_enabled: "Shadows", shadow_range: "Shadow size", shadow_render_power: "Shadow falloff", blur_enabled: "Blur", blur_size: "Blur size", blur_passes: "Blur passes", blur_vibrancy: "Blur colour",
    resize_on_border: "Resize by the border", allow_tearing: "Allow tearing", force_default_wallpaper: "Hyprland's own wallpaper", cursor_theme: "Cursor theme",
    follow_mouse: "Focus follows the pointer", sensitivity: "Pointer speed", gesture_fingers: "Fingers", gesture_direction: "Swipe direction",
    VimLeftKey: "Left", VimDownKey: "Down", VimUpKey: "Up", VimRightKey: "Right"
}
// what only does something in some of the window styles: greyed out in the others
const HYPR_STYLES = { windowOpacity: ["translucent", "liquid"], inactive_opacity: ["translucent", "liquid"], liquidGlassPreset: ["liquid"] }
// help the Lua comment says at more length than a row has room for
const HYPR_HELP = {
    KeyboardLayout: "For the whole desktop: every app, the lock and, after a rebuild, the login screen. With two layouts, Alt + Shift switches. Any other: dotfiles hypr set KeyboardLayout 'us(NAME)' in a terminal.",
    Browser: "The command that opens your browser.",
    Term: "The command that opens a terminal.",
    Editor: "The command that opens your code editor.",
    Files: "The command that opens your files.",
    SysInfo: "What the system info shortcut runs in a terminal.",
    MM: "The key most shortcuts start with.",
    SM: "Shortcuts add it to the main one for a second set.",
    TM: "Shortcuts add it for the stronger form, such as moving a window instead of going to it.",
    QM: "Shortcuts add it for the rest.",
    kb_options: "XKB options. grp:alt_shift_toggle: Alt + Shift goes to the next layout.",
    follow_mouse: "Which window you type into. Always: the one under the pointer. Loose: typing waits for a click. Separate: neither moving nor clicking changes it.",
    sensitivity: "Below 0 is slower, above 0 is faster.",
    touchpad_natural_scroll: "Content follows your fingers, as on a phone.",
    gesture_fingers: "How many fingers swipe between workspaces on the touchpad.",
    gesture_direction: "Which way you swipe to change workspace.",
    vimkeys: "Shortcuts that move between windows take the vim keys below as well as the arrows.",
    gaps_in: "How far windows stay from each other.",
    gaps_out: "How far windows stay from the screen's edge.",
    border_size: "The coloured outline round every window. 0: none.",
    rounding: "How round windows' corners are. 0: square.",
    rounding_power: "2 is a quarter circle; higher is a smoother, squarer curve.",
    windowOpacity: "How solid the window you're using is.",
    inactive_opacity: "How solid every other window is. Never more than the active one.",
    enableSingleWindowGaps: "A window alone on its workspace gets a gap of its own size (below). Off: it has the same gap as the rest.",
    singleWindowGapsOut: "How far a window alone on its workspace stays from the screen's edge.",
    enableSpecialWorkspaceGaps: "Windows on the special workspace stand further in, so you see it is on top.",
    shadow_enabled: "Every window casts one on what's behind it.",
    shadow_range: "How far a shadow reaches.",
    shadow_render_power: "How quickly a shadow fades out. Higher is quicker.",
    blur_enabled: "What is behind see-through windows and panels is blurred.",
    blur_size: "How far each pass spreads the blur.",
    blur_passes: "More is smoother, and more work for the graphics card.",
    blur_vibrancy: "How much more vivid colours get in the blur.",
    groupBar: "Tabs above windows that share one place.",
    resize_on_border: "Drag a window's border or the gap beside it to resize it.",
    allow_tearing: "Fullscreen games may show a frame at once: less delay, but the picture can tear.",
    force_default_wallpaper: "Seen before yours loads.",
    disable_hyprland_logo: "No logo on an empty background.",
    allow_session_lock_restore: "If the lock screen crashes, a new one may take over instead of leaving you locked out.",
    session_lock_xray: "The lock screen grows over the desktop and goes back into its corner. Off: over black.",
    vrr: "The screen refreshes as each frame is ready (FreeSync, G-Sync).",
    xwayland_force_zero_scaling: "X11 apps draw at the screen's own pixels: sharp, but small on a scaled screen.",
    xwayland_use_nearest_neighbor: "Scaled X11 apps look pixelated instead of blurry.",
    cursor_theme: "The pointer's theme by its folder's name.",
    env_xcursor_size: "The pointer inside X11 and GTK apps. Apps already open may keep the old one.",
    env_hyprcursor_size: "The pointer on the desktop and in most windows.",
    env_qt_scale_factor: "Makes Qt apps bigger. Takes at your next login.",
    AnimateStyle: "How windows, workspaces and panels move. Custom: the one from the Animations tab.",
    GameMode: "Frees up the GPU and CPU for games: no blur, shadows, rounding, gaps or window animations, opaque windows, and the desktop widgets stopped. It also turns off quiet mode (lower CPU and GPU power)."
}

// what each choice does, shown while it's the one picked
const HYPR_HELPS = {
    Layout: {
        Scrolling: "Windows stand side by side in columns that run past the screen; the view follows you.",
        Dwindle: "Each new window takes half of the last one's place.",
        Master: "One big window, the others stacked beside it.",
        Monocle: "One window at a time, as big as the screen.",
        Infinite: "Every window floats on a canvas you pan around (after hyprland-infinite-desktop-v2 by Sarods2D)."
    }
}
// what a group's settings hang on stands in that group, over them
const HYPR_GROUPS = { Layout: "Layout", vimkeys: "Navigation keys", windowOpacity: "Window design", inactive_opacity: "Window design" }
// what comes first in its group, in this order (omniformis lists by name)
const HYPR_ORDER = ["windowStyle", "windowOpacity", "Layout", "MM", "SM", "TM", "QM"]
// the page's groups: what you change most first
const HYPR_PAGE = ["Window design", "Layout", "Decoration", "Animation style", "Blur", "Shadows", "General", "Input", "Modifiers", "Navigation keys", "Gestures", "Groupbar", "Environment variables", "Misc"]

// "Select layout (\"Scrolling\", \"Dwindle\")": the choices written into the help, and the help without them
function choicesIn(help) {
    const m = /\(\s*("[^"]*"(?:\s*,\s*"[^"]*")+)\s*\)/.exec(String(help))
    if (!m) return null
    return { options: m[1].split(",").map(s => s.trim().replace(/^"|"$/g, "")), help: String(help).replace(m[0], "").replace(/\s+([.,:;])/g, "$1").replace(/\s{2,}/g, " ").trim() }
}
function helpText(help) {
    const h = String(help || "").replace(/^Select [^.]*? for hyprland\.?\s*/i, "").replace(/^Set (the )?/, "").replace(/^Enable /, "")
    return h ? h.charAt(0).toUpperCase() + h.slice(1) : ""
}

// "Animation Style" → "Animation style" (words in capitals stay)
function sentence(t) {
    return String(t).split(" ").map((w, i) => i === 0 || /^[A-Z0-9]{2,}$/.test(w) ? w : w.charAt(0).toLowerCase() + w.slice(1)).join(" ")
}
// help that only says the name again says nothing
function useful(help, label) { return String(help).toLowerCase().replace(/[^a-z0-9]/g, "") === String(label).toLowerCase().replace(/[^a-z0-9]/g, "") ? "" : help }

function hyprItems(list) {
    return list.map(x => {
        const it = { id: x.key, label: HYPR_LABELS[x.key] || pretty(x.key), group: HYPR_GROUPS[x.key] || sentence(x.category || "General"), value: x.value, help: helpText(x.help) }
        const named = HYPR_CHOICES[x.key], written = choicesIn(x.help)
        if (x.type === "bool") it.type = "bool"
        else if (named) { it.type = "choice"; it.options = named.options; it.optionLabels = named.labels; if (written) it.help = helpText(written.help) }
        else if (x.enums && x.enums.length) { it.type = "choice"; it.options = x.enums; if (written) it.help = helpText(written.help) }
        else if (written) { it.type = "choice"; it.options = written.options; it.help = helpText(written.help) }
        else if (x.type === "number") { it.type = "number"; ranged(it, HYPR_RANGES[x.key]) }
        else it.type = "text"
        if (it.type === "choice" && it.options.indexOf(it.value) < 0 && it.value !== undefined) it.options = it.options.concat([it.value])
        if (it.type === "choice" && !it.optionLabels) it.optionLabels = it.options.map(o => typeof o === "string" ? pretty(o) : String(o))
        if (HYPR_STYLES[x.key]) { it.needs = "windowStyle"; it.needsValue = HYPR_STYLES[x.key] }
        it.help = useful(HYPR_HELP[x.key] || it.help, it.label)
        if (HYPR_HELPS[x.key]) it.helps = HYPR_HELPS[x.key]
        if (x.key === "singleWindowGapsOut") it.needs = "enableSingleWindowGaps"
        if (/^shadow_(range|render)/.test(x.key)) it.needs = "shadow_enabled"
        if (/^blur_(size|passes|vibrancy)/.test(x.key)) it.needs = "blur_enabled"
        if (/^Vim(Left|Down|Up|Right)Key$/.test(x.key)) it.needs = "vimkeys"
        if (/^Master|^Dwindle|^Scrolling|^Infinite/.test(x.key)) { it.needs = "Layout"; it.needsValue = /^[A-Z][a-z]+/.exec(x.key)[0] }
        return it
    }).map((it, i) => ({ it, at: (HYPR_PAGE.indexOf(it.group) + 1 || 99) * 1000 + (HYPR_ORDER.indexOf(it.id) + 1 || 10 + i) }))
      .sort((a, b) => a.at - b.at).map(x => x.it)
}

// ── Dial-E (its Prefs, over IPC: { key, group, label, type: choice | number | bool, value, default, help, options, min, max }) ──
function dialItems(list) {
    return list.map(x => {
        const it = { id: x.key, label: x.label || pretty(x.key), group: x.group || "General", value: x.value, default: x.default, help: x.help || "" }
        if (x.type === "bool") it.type = "bool"
        else if (x.type === "choice") { it.type = "choice"; it.options = x.options || []; it.optionLabels = x.optionLabels || it.options.map(pretty) }
        else if (x.type === "number") {
            it.type = "number"
            const lo = x.min !== undefined ? x.min : 0, hi = x.max !== undefined ? x.max : Math.max(1, x.value * 2)
            const whole = Number.isInteger(lo) && Number.isInteger(hi) && Number.isInteger(+x.value) && hi - lo >= 4
            ranged(it, [lo, hi, x.step || (whole ? 1 : (hi - lo <= 2 ? 0.01 : 0.1)), x.percent ? "%" : String(x.unit || "").trim()])
        } else it.type = "text"
        return it
    })
}

// an Advanced setting's name, from its property's. Media's "gem" is its play / pause button (the
// album art has its own: Art …)
function advancedLabel(type, key) {
    const s = pretty(key)
    return type === "MediaSettings" ? s.replace(/^Gem\b/, "Play button").replace(/\bgem\b/, "play button") : s
}

// where the comment says it for its programmer, or for several settings at once
const ADVANCED_HELP = {
    closeOnEnter: "On: Enter or Space closes the dial after using something. Off: it stays open.", tileSpin: "How long one turn of the selected tile's shape takes. 0: it doesn't turn.",
    volumeGemShape: "The shape of the volume knob's button.", brightnessGemShape: "The shape of the brightness knob's button.",
    holdSelectionWhileTurning: "On: the selected tile only changes once the ring stops. Off: it changes as each tile passes.",
    pillIconShapeTurn: "How far that shape is turned.", pillIconSpin: "How long one turn of the selected pill's shape takes. 0: it doesn't turn.",
    badgeSize: "How big the badge on the selected pill is.", badgeInset: "How far in from the pill's corner it sits.", badgeShape: "Its shape.", badgeIconSize: "How big an icon in it is.", badgeNumberSize: "How big a number in it is.", spinnerSize: "How big it is while something loads.",
    seekStep: "How far one wheel notch seeks.", scrubOnHover: "Resting the pointer on the timeline already shows where you'd seek to. Off: only scrolling it does.", scrubFlatten: "The wave lies flat while you seek.",
    scrubGemScale: "How big the play button gets while you seek.", gemRoll: "How often the play button turns per turn of the ring, so it rolls. 0: it doesn't.", controlGap: "The space between the line's end and the buttons.",
    artEdgeMargin: "What stays clear between the picture and the screen's edges.", artCoverScale: "How big the cover is in its shape. Below 1 its edges are stretched out to fill it.", textClearance: "What stays clear between the words and what's round them.",
    liftedOpacity: "How solid the pill you're dragging stays in its place.", spotReach: "How near a spot you can let go for it to land there.", spotIconSize: "How big a spot's icon is.", spotLabelSize: "How big a spot's name is.", spotStagger: "The time between one spot popping in and the next.",
    flingCarry: "How far a thrown pill flies on, in seconds of its speed.", flingEndScale: "Its size by the time it's gone.",
    baseSize: "How big the dial is, except while Media, Notifications or Settings is selected: those have their own size.",
    dialSize: "How big the dial grows while this is selected.",
    ringRatio: "How far out the tiles sit, as a share of the dial's size.",
    innerRadiusRatio: "How far out the pills sit, as a share of the dial's size. Further out leaves the knobs less room.",
    innerRadiusOffset: "Moves the pills further out, or in below 0.",
    tileSize: "How big a tile is.", tileGap: "The space between two tiles.", selectedTileSize: "How big the selected tile grows.", tileIconSize: "How big the icons on the tiles are.",
    tileWiggleDeg: "How far a tile tilts when it's selected.", tileWiggleIn: "How long it takes to tilt.", tileWiggleOut: "How long it takes to settle back.",
    sliceInset: "What stays clear between a slice and the band's edges.", sliceGap: "The channel between two slices.", sliceCorner: "How round a slice's corners are.",
    bandThickness: "How thick the band behind the tiles is.", bandExtraDeg: "How far the band runs on past the screen's edge, so you don't see it end.", bandSweep: "How much of a circle the band is, in a corner. On an edge it's 90° more.",
    bandEdgeMargin: "How much of the band shows on each side of the tiles.",
    snapThreshold: "How soon the ring snaps to a tile after a scroll. Lower is sooner.", snapDuration: "How long the snap takes.",
    innerSnapThreshold: "How soon the pills snap into place after a scroll. Lower is sooner.", innerSnapDuration: "How long the snap takes.",
    knobsEnabled: "Volume and brightness between the two rings: scroll or drag one to turn it, click the volume to mute.",
    rimTrack: "How thick the sliders are.", rimCorner: "How round a slider's ends are.", rimInnerCorner: "How round it is beside the handle.", rimHandleLength: "How long the handle is.",
    rimHandleWidth: "How wide the handle is.", rimHandleHeldWidth: "How wide the handle is while you hold it.", rimHandleGap: "The gap on each side of the handle.", rimStopSize: "The dot at a slider's end.",
    rimStopInset: "How far that dot is from the end.", rimIconSize: "How big the icon in the slider is.", rimIconInset: "How far the icon is from the slider's start.", rimNumberSize: "How big the number is.",
    rimGap: "The space between the band and the sliders, and between them and the dial's edge.", rimEndPad: "What stays clear at each end, where the screen's edge cuts the arc.", rimSplit: "The space between the two sliders.",
    rimRingGap: "The space left between the two rings while the levels are sliders.", rimNotch: "How far one wheel notch moves a slider.",
    knobThickness: "How much room one knob takes.", knobSpacing: "The space between the two knobs.", knobTickDeg: "The angle between two ticks. One tick is 1 %.", knobNotch: "How much one wheel notch changes it.",
    knobTickWidth: "How thick a tick is.", knobTickShort: "How long a tick is.", knobTickLong: "How long every tenth tick is.",
    knobGemGapDeg: "How far from the button the ticks stay hidden.", knobGemFadeDeg: "Over how much more they fade in.", knobGemSize: "How big a knob's button is.", knobIconSize: "How big the icon in it is.", knobNumberSize: "How big the number in it is.",
    knobGemHoverGrow: "How much a knob's button grows under the pointer.", knobIconHoverGrow: "How much its icon grows under the pointer.", knobGemRoll: "How far the button turns as the ring turns, so it rolls along. 0: it doesn't.",
    knobNumberHold: "How long the number stays after a change, before the icon comes back.",
    knobPopScale: "How big a knob's button gets when its value changes.", knobPopIn: "How long it takes to grow.", knobPopOut: "How long it takes to settle.",
    knobStretchMax: "How far a knob stretches when you drag it past 0 or 100 %.", knobStretchResistance: "How little hand movement gets it there: higher is less.", knobStretchTrigger: "How much of that stretch counts as pulled: let go there past 0 % and the volume mutes.",
    knobStretchSwell: "How much the button swells at a full stretch.", knobShakeDeg: "How far it shakes when the pull counts.",
    knobReachPower: "Drag from further out than the ring for finer steps. 0: off. Higher: finer.",
    dateX: "Where the date sits, sideways from the corner.", dateY: "Where the date sits, away from the edge.", dateScale: "How big the date is.", dateRotation: "How far it tilts.", dateInset: "Pulls the date closer to the screen's edge; below 0 further from it.",
    clockSpread: "On an edge: how far round the dial the hours and minutes sit from the date.", clockDistance: "On an edge: how far they sit from the dial's middle.", clockCornerGap: "In a corner: how far the hours and minutes sit from the date.", clockScale: "How big the clock is.",
    clockFormat: "How the hours are counted.", clockSize: "The smallest a number's shape gets.", clockPadding: "The room round the digits.", clockFontSize: "How big the digits are.", clockDrop: "How far new digits drop in from.",
    clockAmPmGap: "How far AM / PM sits from the date.", clockAmPmSize: "How big its shape is.", clockAmPmFontSize: "How big its letters are.", clockGap: "The space between the hours and the minutes.",
    timelineZone: "How near the timeline a scroll seeks.", timelinePush: "How far out a timeline in place of the pills sits.", timelineInnerZone: "How near that one a scroll seeks.", timelineOffset: "How much further out than the inner ring the timeline sits.",
    timelineSnap: "How long the timeline takes to settle.", scrubHold: "How long after your last scroll it follows the song again.", ringSettleDelay: "How long the outer ring must rest before the wheel reaches the pills or the timeline.",
    cornerBase: "The size the corner card is drawn at before it's scaled.", cornerOffset: "What stays clear between the card and the pills.", cornerMinScale: "The smallest the card gets.", cornerDistance: "How far from the corner the card sits.",
    pillHeight: "How high a pill is.", pillSlotWidth: "The room each pill gets along the ring.", pillGap: "The space between two pills.", pillPadding: "The space round a pill's icon and name.", pillIconSize: "How big a pill's icon is.", pillLabelSize: "How big a pill's name is.",
    m3Pills: "On: soft Material pills. Off: plain rounded ones.", pillIconShape: "The shape behind each pill's icon.", selectedPillIconShape: "The shape it turns into on the selected pill.",
    pillWiggleDeg: "How far a pill tilts when it's selected.", pillWiggleIn: "How long it takes to tilt.", pillWiggleOut: "How long it takes to settle back.",
    selectedPillGrowW: "How much longer the selected pill gets.", selectedPillGrowH: "How much higher it gets.", selectedPillScale: "How much bigger it gets on top of that.",
    badgeSpinInDeg: "How far the badge turns as it comes in.", badgePopDuration: "How long it takes to grow.", badgeSpinDuration: "How long it takes to turn.",
    innerBandMargin: "The space between the pills and their band's edges.", innerBandExtraDeg: "How far the band runs on past the screen's edge.", innerBandSweep: "How much of a circle the band is, in a corner. On an edge it's 90° more.",
    playedThickness: "How thick the played part is.", restThickness: "How thick the part still to play is.", stopSize: "The dot at the end of the line. 0: none.", tickDeg: "The angle between two points of the line. Smaller is smoother, and more work.",
    waveHeight: "How high the wave is while playing.", pausedWaveHeight: "How high it is while paused.", wavelength: "How long one wave is.", wavePiece: "The longest straight bit the wave is drawn with. Smaller is smoother, and more work.",
    waveSpeed: "How long a wave takes to travel its own length. Smaller is faster.", waveEase: "Over how many ticks the wave flattens before the play button.", waveFade: "How long the wave takes to calm down or rise.",
    gemSize: "How big the play button is.", gemShape: "The play button's shape.", gemIconSize: "How big its icon is.", gemSpin: "How long one turn takes while playing. 0: it doesn't turn.",
    gemPopScale: "How big the play button gets as you play or pause.", gemPopIn: "How long it takes to grow.", gemPopOut: "How long it takes to settle.", gemPausedTertiary: "The play button takes the theme's third colour while paused.",
    scrubThicken: "How much thicker the line gets while you seek.", scrubTertiary: "The played part takes the theme's third colour while you seek.",
    trackContainer: "On: the part still to play is in the theme's second colour. Off: a grey line.",
    sideSize: "How big Previous and Next are.", sideGap: "The space between them and the play button.", sideIconSize: "How big their icons are.", sideShape: "Their shape.", sideHoverScale: "How big they get under the pointer.", sidePressScale: "How big they are while pressed.",
    sideHotShape: "The shape they turn into under the pointer.", sideHotTurn: "How far they turn then.", sideTurnDuration: "How long that takes.",
    artShape: "The album art's shape.", artSpin: "The album art turns while music plays.", artSpinDuration: "How long one turn takes.", artSpinMode: "Whole cover: it turns like a record. Only the edge: the picture stays upright.",
    artInset: "Pulls the art closer to the screen's edge; below 0 further from it.", artFill: "How big the art is in the room it has.",
    seekShade: "How dark the art gets while you point at the timeline.", seekTimeSize: "How big the time you'd seek to is.", seekLengthSize: "How big the song's length under it is.",
    seekPopScale: "How big the time gets each time it changes.", seekPopIn: "How long it takes to grow.", seekPopOut: "How long it takes to settle.",
    titleSize: "How big the title is.", titleWeight: "How bold the title is.", artistSize: "How big the artist is.", textGap: "The space between the picture and the first line.", lineGap: "The space between two lines.",
    textMaxDeg: "The longest a line runs along its arc before it's cut.", textEdgeDeg: "What stays clear at each screen edge.", textOffset: "Moves both lines further out; below 0 closer in.", textShiftDeg: "Turns both lines along their arc.",
    artSize: "How big the picture in the middle is.", valueSize: "How big a short value is.", valueSmallSize: "How big a longer value is.", valueMaxWidth: "The widest a value gets before it's cut.", noteSize: "How big the small line is.", bodySize: "How big the text is.",
    overInnerRing: "The words may also take the pills' place where there are none.",
    jiggleDeg: "How far a pill tilts each way.", jiggleLift: "How far it bobs.", jigglePeriod: "How long one wiggle takes.", ghostSize: "How big the icon you drag is.", ghostIconSize: "How big the picture in it is.",
    ghostShape: "Its shape.", ghostHotShape: "Its shape over a place it can land.", ghostFlingShape: "Its shape when you can throw it away.", ghostPickScale: "Its size as you pick it up.", ghostHotScale: "Its size over a place it can land.",
    ghostTilt: "How far it leans into the way it moves.", ghostTiltMax: "The furthest it leans.", spotRadius: "How big a spot is.", spotHotRadius: "How big it is with the icon over it.",
    spotOutline: "How thick an empty spot's dashed outline is.", spotDash: "How long a dash is, in outline widths.", spotDashGap: "The gap between two dashes, in outline widths.",
    pullStraightness: "How straight out you must drag the Screenshot pill to pull it off the ring. Higher is straighter.", previewRadius: "How round the dashed rectangle's corners are.", previewOutline: "How thick its outline is.",
    flingSpeed: "How fast you must throw a device's pill to disconnect it. Slower, and it comes back.", flingSmoothing: "Over how long the speed is measured.", flingStale: "How long you may hold still before letting go no longer counts as a throw.",
    tileInhaleScale: "How big a tile grows under what you drag onto it.", tileLiftedOpacity: "How solid the tile you lifted stays.", hintGap: "How far a hint is from the dial.", hintPadding: "The room round its words.", hintFontSize: "How big its words are.", hintMargin: "How close to the screen's edges it may get.",
    saveDir: "The folder screenshots are saved in. ~ is your home.", namePrefix: "What every screenshot's name starts with.", dateFormat: "The date after it: yyyy is the year, MM the month, dd the day, HH the hour, mm the minutes, ss the seconds.",
    tempDir: "Where a screenshot is kept until it's saved.", freezeDelay: "How long to wait before the screen is frozen, so the dial is gone from the picture.",
    startWidth: "How wide the rectangle starts.", startHeight: "How high it starts.", minSize: "The smallest it can get.", borderWidth: "How thick the line round it is.", scrimOpacity: "How dark the screen outside it gets.",
    cornerArm: "How long a corner's handle is.", cornerThickness: "How thick it is.", edgeLength: "How long a side's handle is.", edgeThickness: "How thick it is.", handleReach: "How near the pointer must be to grab a handle.", handleHoverScale: "How much a handle grows under the pointer.",
    handleHaloSize: "How big the soft circle behind a handle is.", hoverOpacity: "How strong that circle is under the pointer.", pressedOpacity: "How strong it is while pressed.",
    chipHeight: "How high the size label is.", chipPadding: "The space beside its text.", chipFontSize: "How big its text is.", chipGap: "How far it is from the rectangle.",
    toolbarHeight: "How high the toolbar is.", toolbarPadding: "The space inside its edge.", toolbarGap: "The space between two buttons.", toolbarOffset: "How far it stays from the rectangle and the screen's edges.",
    buttonSize: "How big its buttons are.", buttonPressedRadius: "How round a button is while pressed.", buttonIconSize: "How big their icons are.",
    fabSize: "How big the Copy button is.", fabRadius: "How round it is.", fabPressedRadius: "How round it is while pressed.", fabIconSize: "How big its icon is.",
    tooltipDelay: "How long you point at a button before its name shows.", tooltipHeight: "How high the name's label is.", tooltipFontSize: "How big its text is.",
    flashOpacity: "How bright the flash is.", flashDuration: "How long it takes to fade.", showPeek: "A small copy waits in the corner before it's saved. Off: the screenshot is copied and saved at once.", peekSize: "How long its longest side is.", peekMargin: "How far it is from the screen's edges.", peekTime: "How long it waits. Pointing at it holds it.",
    snackbarTime: "How long a message that something went wrong stays.", snackbarHeight: "How high that message is.", snackbarFontSize: "How big its text is.", snackbarOffset: "How far it is from the bottom of the screen.",
    ringRadius: "How far from the screen's middle the beads sit.", ringWidth: "The room the beads have.", ringEdge: "The border on each side of them.", tickSize: "How big the marks in the borders are.", stepDeg: "The angle between two beads. 15: 24 of them go round.",
    beadSize: "How big a bead is.", beadSelectedScale: "How much bigger the newest one is.", beadFadeFrom: "Where round the ring old beads start to fade.", beadFadeTo: "Where they are gone.", beadStagger: "The time between two beads leaving as the ring is cleared.",
    markSize: "How big the lock at the top is.", markIconSize: "How big its icon is.", markGap: "How far it is from the ring.", markDeg: "Where on the ring it sits. -90: at the top.", dialMargin: "What the dial has outside the lock.",
    textInset: "How far inside the ring the words run.", dateFontSize: "How big the date is.", statusFontSize: "How big what it says is.",
    restScrim: "How much the wallpaper is dimmed at rest.", awakeScrim: "How much while you type.", sharpScrimExtra: "How much more while it isn't blurred yet.",
    eclipsePitch: "The space from one bead to the next.", eclipseDotSize: "How big a bead is.", eclipseDotShape: "Every bead's shape. Default: each has its own.", eclipseDrift: "How far the beads lean towards the pointer.", eclipseDriftReach: "How near it has to be.",
    restAfter: "How long without a key or a move before the ring folds away.", wrongHold: "How long the ring rattles after a wrong password.", statusHold: "How long “Wrong password” stays.", eclipseLaunchStagger: "The time between two beads setting off as the lock opens."
}
// the comment over a setting in its file, as help: what only its programmer needs (names out of the code, the
// tokens it came from) left out, and its shorthand written out
function advancedHelp(e) {
    if (ADVANCED_HELP[e.key] !== undefined) return ADVANCED_HELP[e.key]
    if (e.shared) return ""         // (it's about the settings under it too)
    const code = /\b[a-z]+[A-Z]\w*|\.ts\b|\.qml\b|\.js\b|\bM3E?\b|tokens?\b|curve\b|spring\b/
    let s = String(e.help || "").replace(/\s*\(([^()]*)\)/g, (all, inner) => code.test(inner) || /^(px|ms|degrees|0\.\.1|e\.g\..*)$/.test(inner.trim()) ? "" : all)
        .replace(/\btrue:\s*/, "On: ").replace(/;?\s*\bfalse:\s*/, ". Off: ").replace(/\.\. Off/, ". Off")
        .replace(/^ms (?!for )/, "Time ").replace(/^ms for/, "Time for").replace(/\b(\d+)\.\.(\d+)\b/g, "$1 to $2").replace(/\bpx\b/g, "pixels")
    s = s.split(/(?<=[.;])\s+/).filter(p => !code.test(p)).join(" ").replace(/[\s,;:]+$/, "").trim()
    return s ? s.charAt(0).toUpperCase() + s.slice(1) + (/[.!?…"”)]$/.test(s) ? "" : ".") : ""
}
const ADVANCED_CHOICES = {
    clockFormat: [["12h", "12hAmPm", "24h"], ["1:05", "1:05 PM", "13:05"]],
    artSpinMode: [["whole", "edge"], ["Whole cover", "Only the edge"]]
}

// one settings file of Dial-E's Advanced (primitive/Advanced.qml) as items, under `group`; and a change to one
function advancedItems(advanced, file, group, shapes) {
    return (advanced.schema[file.type] || []).map(e => {
        const it = { id: "advanced/" + file.type + "/" + e.key, group: group + " · " + e.section, label: advancedLabel(file.type, e.key), help: advancedHelp(e),
                     type: e.kind, value: advanced.valueOf(file.type, e.key), default: advanced.defaultOf(file.type, e.key) }
        // a shape: one of the M3 shapes, from a menu ("" where that is its default: Default)
        if (e.kind === "text" && /Shape$/.test(e.key)) {
            const blank = it.default === ""
            it.type = "choice"
            it.options = (blank ? [""] : []).concat(shapes)
            it.optionLabels = (blank ? ["Default"] : []).concat(shapes.map(pretty))
        }
        const named = ADVANCED_CHOICES[e.key]
        if (named) { it.type = "choice"; it.options = named[0]; it.optionLabels = named[1] }
        return e.kind === "number" ? ranged(it, advanced.rangeOf(file.type, e.key)) : it
    })
}
function setAdvanced(advanced, id, v) {
    const p = id.split("/")
    return v === advanced.defaultOf(p[1], p[2]) ? advanced.reset(p[1], p[2]) : advanced.set(p[1], p[2], v)
}

// ── Puffy (omniformis qs list --json: { key: value }) ── its titles and help are the ones
// Puffy's old settings page used
const PUFFY_TITLES = {
    "desktopWeatherPlace": "Town",
    "desktopWeatherUnit": "Degrees",
    "desktopWaterGoal": "Glasses a day",
    "desktopSystemVitalsShowDisk": "Show the disk",
    "desktopIconsPlacement": "Placement",
    "desktopIconsSpacing": "Grid spacing",
    "desktopFolderStyle": "Open folder",
    "desktopFolderOpening": "Folder animation",
    "clockShape": "Desktop clock outline shape",
    "clockDateShape": "Clock pill date badge shape",
    "clockDateBadgeColor": "Clock pill date badge colour",
    "clockShowTicks": "Show hour marks",
    "clockShowCenterDot": "Show the centre dot",
    "clockShowDate": "Show orbiting date",
    "clockSecondHandStyle": "Second hand style",
    "clockHandThickness": "Clock hand thickness",
    "wallpaperMaskShape": "Wallpaper mask shape",
    "wallpaperMaskScale": "Wallpaper mask scale",
    "wallpaperMaskColor": "Wallpaper mask colour",
    "wallpaperMaskEnabled": "Enable wallpaper mask",
    "wallpaperMaskOffsetX": "Wallpaper mask X offset",
    "wallpaperMaskOffsetY": "Wallpaper mask Y offset",
    "controlCenterGrid": "Control centre grid",
    "mediaPlayerShape": "Media player widget shape",
    "mediaPlayerArtScale": "Media player art scale",
    "mediaPlayerArtPops": "Album art sticks out",
    "mediaPlayerArtOffsetX": "Media player art X offset",
    "mediaPlayerArtOffsetY": "Media player art Y offset",
    "mediaPlayerWaveThickness": "Media player wave thickness",
    "mediaPlayerOrientation": "Orientation",
    "mediaPlayerLyricsExpansion": "Lyrics direction",
    "mediaPlayerLyricsAutoScroll": "Auto scroll",
    "mediaPlayerExpandOverlaps": "Grow over the tiles below",
    "desktopMediaPlayerAnchorExpandFix": "Keep its place when it grows",
    "desktopAudioVisualizerShape": "Audio visualizer bar shape",
    "desktopAudioVisualizerShapeMode": "Audio visualizer bar shape mode",
    "desktopAudioVisualizerColorMode": "Audio visualizer colour mode",
    "desktopAudioVisualizerColor": "Audio visualizer custom colour",
    "desktopAudioVisualizerGradientStart": "Audio visualizer gradient start colour",
    "desktopAudioVisualizerGradientEnd": "Audio visualizer gradient end colour",
    "desktopAudioVisualizerLayout": "Audio visualizer arrangement",
    "desktopAudioVisualizerLineArrangement": "Audio visualizer line arrangement",
    "desktopAudioVisualizerPositionShape": "Audio visualizer position shape",
    "desktopAudioVisualizerShapeSize": "Audio visualizer shape size",
    "desktopAudioVisualizerLineThickness": "Audio visualizer line thickness",
    "desktopAudioVisualizerLineMirror": "Audio visualizer line mirror",
    "desktopAudioVisualizerLineDirection": "Audio visualizer line direction",
    "desktopAudioVisualizerSpacing": "Audio visualizer shape spacing",
    "desktopAudioVisualizerRadius": "Audio visualizer radius / movement",
    "desktopAudioVisualizerPresets": "Audio visualizer layout presets",
    "gameMode": "Game mode optimization",
    "animationDuration": "Master animation duration",
    "flickDeceleration": "Scroll deceleration rate",
    "maximumFlickVelocity": "Max scroll velocity",
    "blurAmount": "Picture blur",
    "panelOpacity": "Main panel opacity",
    "widgetOpacity": "Opacity",
    "componentOpacity": "Inner component opacity",
    "radiusAmount": "Corner roundness",
    "cornerPower": "Corner curve (squircle)",
    "componentColors": "Inner component colours",
    "fontWeight": "Interface font weight",
    "fontItalic": "Interface font italic",
    "fontRounding": "Interface font rounding",
    "fontGrading": "Interface font grade",
    "fontBaselineEnabled": "Relative font baseline config",
    "pillPosition": "Panel screen position",
    "clockPillMode": "Clock pill visibility",
    "panelStyle": "Panel visual style",
    "gaps_in": "Inner window gaps",
    "gaps_out": "Outer window gaps",
    "border_size": "Window border size",
    "rounding": "Window corner rounding",
    "rounding_power": "Rounding super-ellipse power",
    "follow_mouse": "Follow mouse focus",
    "sensitivity": "Cursor sensitivity",
    "touchpad_natural_scroll": "Touchpad natural scrolling",
    "force_default_wallpaper": "Default hyprland wallpaper",
    "gesture_direction": "Swipe gesture direction",
    "AnimateStyle": "System animation style",
    "Layout": "Window tiling layout",
    "radiusSmall": "Corner radius (Small)",
    "radiusMedium": "Corner radius (Medium)",
    "radiusLarge": "Corner radius (Large)",
    "radiusExtraLarge": "Corner radius (Extra large)",
    "spacingSmall": "Spacing gap (Small)",
    "spacingMedium": "Spacing gap (Medium)",
    "spacingLarge": "Spacing gap (Large)",
    "paddingSmall": "Internal padding (Small)",
    "paddingMedium": "Internal padding (Medium)",
    "paddingLarge": "Internal padding (Large)"
}

const PUFFY_HELP = {
    "controlCenterGrid": "How many tiles the control centre holds: columns × rows. Tiles that no longer fit go back to the ones to add.",
    "clockShowTicks": "Twelve marks round the clock's edge, one for each hour.",
    "clockShowCenterDot": "The dot the hands turn on.",
    "clockShape": "The shape of the desktop clock.",
    "clockDateShape": "The shape behind the date in the clock pill.",
    "clockDateBadgeColor": "The colour of the date and month badges in the clock pill.",
    "wallpaperMaskShape": "The shape the wallpaper is shown in.",
    "wallpaperMaskScale": "How big the shape is.",
    "wallpaperMaskColor": "The colour around the shape.",
    "wallpaperMaskEnabled": "Shows the wallpaper inside a shape, with a plain colour around it.",
    "wallpaperMaskOffsetX": "Moves the shape left or right.",
    "wallpaperMaskOffsetY": "Moves the shape up or down.",
    "mediaPlayerShape": "The shape the album art is cut to.",
    "mediaPlayerArtScale": "How big the album art is. Upright, it stays above the song's name and progress bar, and the card grows with it.",
    "mediaPlayerArtPops": "The album art stands over the edge of the media player instead of being cut off there: the top edge, or the bottom one with a Y offset that moves it down.",
    "mediaPlayerArtOffsetX": "Moves the album art left or right. In Puffy's control center it stops, and gets smaller, where the panel's edge would cut it.",
    "mediaPlayerArtOffsetY": "Moves the album art up or down. Upright it never covers the song's name: down, it only goes back into the card.",
    "mediaPlayerWaveThickness": "How thick the wavy progress line is.",
    "mediaPlayerOrientation": "Choose between a Horizontal or Vertical layout for the Media Player.",
    "mediaPlayerLyricsExpansion": "Direction in which the media player expands to show lyrics.",
    "mediaPlayerLyricsAutoScroll": "Enable automatic scrolling and active line highlighting for synchronized lyrics.",
    "desktopIconsPlacement": "Grid: icons snap into rows and columns. Free: they stay exactly where you drop them. Each remembers its own places.",
    "desktopIconsSpacing": "How much further apart the grid's rows and columns are.",
    "desktopFolderStyle": "What a folder looks like open: a card, a circle or a cookie with its apps in a ring, one long row, or the whole screen. Its icon on the desktop takes the same shape.",
    "desktopFolderOpening": "Grow: the folder grows out of its icon. Bloom: its apps fly out one after another. Spin: it turns as it grows. Fade: it only appears.",
    "desktopIconsEnabled": "What is in your Desktop folder, on the wallpaper: folders, apps and files. A click opens one, a folder right there. Drag it anywhere, into a folder, or an app onto an app to make a folder of both; right-click for the rest.",
    "desktopMediaPlayerAnchorExpandFix": "When the player is pinned to the wallpaper's shape, it keeps its place as it grows to show lyrics.",
    "mediaPlayerExpandOverlaps": "When the player grows to show lyrics, it covers the tiles below instead of pushing them down.",
    "desktopAudioVisualizerShape": "What each bar looks like. In a grid it's the dots: a circle makes a fine, plain grid.",
    "desktopAudioVisualizerShapeMode": "Single: every bar has the one shape below. All shapes: they go through every M3 shape.",
    "desktopAudioVisualizerColorMode": "Theme: the theme's accents, warmer where it's louder. Custom: one colour. Gradient: a blend of two.",
    "desktopAudioVisualizerColor": "The colour of every bar.",
    "desktopAudioVisualizerGradientStart": "Where the blend starts.",
    "desktopAudioVisualizerGradientEnd": "Where the blend ends.",
    "desktopAudioVisualizerLayout": "How the music is drawn.",
    "desktopAudioVisualizerLineArrangement": "Row: a flat line. Shape: a closed loop round the outline below, pulsing with the beat.",
    "desktopAudioVisualizerPositionShape": "The outline the bars or the line sit on, the ball of a grid, or the plate the sand lies on.",
    "desktopAudioVisualizerShapeSize": "How big each bar's shape is; the dots of a grid, the grains of sand.",
    "desktopAudioVisualizerLineThickness": "How thick the line is. Only Lines has one, not Linear, Circular, Grid or Sand.",
    "desktopAudioVisualizerLineMirror": "Bass at both ends, treble in the middle.",
    "desktopAudioVisualizerLineDirection": "Which way the row reads. Top and bottom turn it upright.",
    "desktopAudioVisualizerSpacing": "The gap between neighbouring shapes.",
    "desktopAudioVisualizerRadius": "How big the ring, the grid's ball or the sand's plate is.",
    "animationDuration": "How long the shell's small animations take, in milliseconds.",
    "flickDeceleration": "How quickly a list slows down after you flick it.",
    "maximumFlickVelocity": "The fastest a list scrolls after a flick.",
    "blurAmount": "How blurred Puffy's own pictures are: the cover behind the player, the wallpaper round its shape. What Hyprland blurs is on its page, under Blur.",
    "panelOpacity": "How solid Puffy's panels are, unless the shell style is solid (All shells → Style).",
    "widgetOpacity": "How solid the widgets are, unless the widget style is solid (All shells → Style). Below 60 % Hyprland stops blurring what is behind them.",
    "componentOpacity": "How solid the buttons and lists inside panels are.",
    "desktopWeatherEnabled": "Now and the next days, from open-meteo.com.",
    "desktopWeatherPlace": "The town the weather is for. It is sent to open-meteo.com, which needs no account; empty asks for nothing.",
    "desktopTodoEnabled": "A list to tick off.",
    "desktopWaterEnabled": "Counts the glasses of water you drink.",
    "desktopBatteryEnabled": "How full your headphones, mouse and other Bluetooth devices are.",
    "radiusAmount": "Scales every rounded corner of the shell: higher is rounder. Windows have their own, on the Hyprland page.",
    "cornerPower": "The shape of every corner, the panels' and what's in them: 2 is a quarter circle, 4 a smooth squircle, higher is squarer.",
    "componentColors": "The tiles, sliders, buttons and lists inside panels. Black and white: white on a dark theme, black on a light one, whatever the scheme's colours. The panels keep their colour, and errors stay red.",
    "fontWeight": "How bold the text is, from 100 (thin) to 1000 (black).",
    "fontItalic": "Sets the shell's text in italics.",
    "fontRounding": "Rounds the letters' corners (only fonts made for it change).",
    "fontGrading": "Makes text heavier or lighter without changing its width, so lines don't move (only fonts made for it change).",
    "fontBaselineEnabled": "Adds the weight, grade and rounding to each text's own instead of replacing it, so bold stays bolder than the rest.",
    "pillPosition": "The screen edge the panel sits on.",
    "clockPillMode": "Always visible keeps a strip of the screen for it, so windows stay clear. Dodge windows shows it on an empty screen and hides it when a window reaches it. Auto hide shows it when you point at it.",
    "panelStyle": "Floating stands off the screen's edge, Attached sits flush against it, Framed also runs a frame round the screen.",
    "gaps_in": "The gap between windows.",
    "gaps_out": "The gap between windows and the screen's edge.",
    "border_size": "How thick the coloured outline round windows is.",
    "rounding": "How round windows' corners are.",
    "rounding_power": "The shape of windows' corners: 2 is a quarter circle, higher is smoother and squarer.",
    "follow_mouse": "Which window you type into. Off: the one you click. Always: the one under the pointer. Loose: scrolling follows the pointer, typing waits for a click. Separate: neither moving nor clicking changes it.",
    "sensitivity": "Pointer speed: below 0 is slower, above 0 is faster.",
    "touchpad_natural_scroll": "Content follows your fingers on the touchpad, as on a phone.",
    "force_default_wallpaper": "Hyprland's own wallpaper, seen before yours loads. Off and 1 hide its anime pictures.",
    "gesture_direction": "Which way you swipe on the touchpad to change workspace.",
    "AnimateStyle": "The style of the window animations.",
    "radiusSmall": "The corner radius of small parts.",
    "radiusMedium": "The corner radius of standard parts.",
    "radiusLarge": "The corner radius of large containers.",
    "radiusExtraLarge": "The corner radius of the biggest surfaces.",
    "spacingSmall": "The gap between things that belong together.",
    "spacingMedium": "The gap between neighbouring things.",
    "spacingLarge": "The gap between sections.",
    "paddingSmall": "The space inside small parts.",
    "paddingMedium": "The space inside standard parts.",
    "paddingLarge": "The space inside large containers."
}

const SHAPES = ["Circle", "Square", "Slanted", "Arch", "Flag", "Arrow", "Semicircle", "Oval", "Pill", "Triangle", "Diamond", "Clamshell", "Pentagon", "Gem", "VerySunny", "Sunny", "4SidedCookie", "6SidedCookie", "7SidedCookie", "9SidedCookie", "12SidedCookie", "GhostIsh", "4LeafClover", "8LeafClover", "Burst", "SoftBurst", "Boom", "SoftBoom", "Flower", "Puffy", "PuffyDiamond", "PixelCircle", "PixelTriangle", "Bun", "Heart"]
const CLOCK_SHAPES = ["Circle", "Square", "VerySunny", "Sunny", "4SidedCookie", "6SidedCookie", "7SidedCookie", "9SidedCookie", "12SidedCookie", "SoftBurst", "SoftBoom", "Flower", "Puffy", "Bun"]
const ROLES = ["primary", "secondary", "tertiary", "surface_variant", "error", "background"]
const PUFFY_CHOICES = {
    wallpaperMaskShape: SHAPES, mediaPlayerShape: SHAPES, desktopAudioVisualizerShape: SHAPES, desktopAudioVisualizerPositionShape: SHAPES,
    clockShape: CLOCK_SHAPES, clockDateShape: CLOCK_SHAPES, 
    wallpaperMaskColor: ["transparent"].concat(ROLES), clockDateBadgeColor: ["transparent"].concat(ROLES),
    desktopAudioVisualizerColor: ROLES, desktopAudioVisualizerGradientStart: ROLES, desktopAudioVisualizerGradientEnd: ROLES,
    desktopWeatherUnit: ["Celsius", "Fahrenheit"], desktopIconsPlacement: ["Grid", "Free"], desktopFolderStyle: ["Card", "Circle", "Cookie", "Row", "Full Screen"], desktopFolderOpening: ["Grow", "Bloom", "Spin", "Fade"],
    clockSecondHandStyle: ["Orbiting Dot", "Traditional Line", "Hidden"],
    mediaPlayerOrientation: ["Horizontal", "Vertical"], mediaPlayerLyricsExpansion: ["Horizontal", "Vertical"],
    panelStyle: ["Floating", "Attached", "Framed"], clockPillMode: ["Always Visible", "Dodge Windows", "Auto Hide"],
    pillPosition: ["Top", "Bottom", "Left", "Right"], controlCenterGrid: ["3x3", "3x4", "4x3", "4x4", "4x5", "5x3", "5x4", "6x3"], componentColors: ["scheme", "mono"],
    desktopAudioVisualizerLayout: ["Linear", "Circular", "Grid", "Sand", "Lines"], desktopAudioVisualizerLineArrangement: ["Row", "Shape"],
    desktopAudioVisualizerShapeMode: ["Single", "All Shapes"], desktopAudioVisualizerColorMode: ["Theme", "Custom", "Gradient"],
    desktopAudioVisualizerLineDirection: ["Left to Right", "Right to Left", "Top to Bottom", "Bottom to Top"]
}
const PUFFY_HELPS = {
    desktopAudioVisualizerLayout: {
        Linear: "Bars side by side in a row.",
        Circular: "Bars round an outline, pulsing outward.",
        Grid: "A fine grid of dots wrapped into a ball that bulges with the music.",
        Sand: "Sand on a metal plate, gathering into figures as the notes make it sing.",
        Lines: "One line through every bar's peak."
    }
}
// what only does something with another setting on, or on one of these values: greyed out otherwise. (Each leads on
// to what that one needs in turn.)
const PUFFY_NEEDS = {
    desktopIconsSpacing: ["desktopIconsPlacement", "Grid"],
    desktopAudioVisualizerShapeMode: ["desktopAudioVisualizerLayout", ["Linear", "Circular", "Grid"]],
    desktopAudioVisualizerShape: ["desktopAudioVisualizerShapeMode", "Single"],
    desktopAudioVisualizerColor: ["desktopAudioVisualizerColorMode", "Custom"],
    desktopAudioVisualizerGradientStart: ["desktopAudioVisualizerColorMode", "Gradient"],
    desktopAudioVisualizerGradientEnd: ["desktopAudioVisualizerColorMode", "Gradient"],
    desktopAudioVisualizerLineArrangement: ["desktopAudioVisualizerLayout", "Lines"],
    desktopAudioVisualizerLineThickness: ["desktopAudioVisualizerLayout", "Lines"],
    desktopAudioVisualizerLineMirror: ["desktopAudioVisualizerLineArrangement", "Row"],
    desktopAudioVisualizerLineDirection: ["desktopAudioVisualizerLineArrangement", "Row"],
    desktopAudioVisualizerPositionShape: ["desktopAudioVisualizerLayout", ["Circular", "Grid", "Sand", "Lines"]],
    desktopAudioVisualizerRadius: ["desktopAudioVisualizerLayout", ["Circular", "Grid", "Sand", "Lines"]],
    wallpaperMaskShape: ["wallpaperMaskEnabled"], wallpaperMaskScale: ["wallpaperMaskEnabled"], wallpaperMaskColor: ["wallpaperMaskEnabled"],
    wallpaperMaskOffsetX: ["wallpaperMaskEnabled"], wallpaperMaskOffsetY: ["wallpaperMaskEnabled"]
}
// (choices whose own word says too little)
const PUFFY_WORDS = { scheme: "Theme", mono: "Black and white" }
// a widget pinned to a point of the wallpaper's shape (its ids end in these)
const ANCHOR_TEXT = {
    AnchorEnabled: ["Pin to the wallpaper's shape", "Puts the widget on a point of the wallpaper's shape, so it moves when the shape does."],
    AnchorCurve: ["Point on the shape", "Which of the shape's points it sits on, counted round from the first."],
    AnchorPoint: ["Part that sits on it", "Which part of the widget sits on the point: a corner, the middle of an edge, or its centre."]
}
const ANCHORS = ["TopLeft", "TopCenter", "TopRight", "MiddleLeft", "Center", "MiddleRight", "BottomLeft", "BottomCenter", "BottomRight"]
function puffyRange(key) {
    const r = {
        clockHandThickness: [2, 24, 1, "px"], desktopIconsSpacing: [0, 80, 4, "px"], desktopWaterGoal: [1, 16, 1], fontWeight: [100, 1000, 100], fontRounding: [0, 100, 1], fontGrading: [-200, 150, 1],
        cornerPower: [2, 10, 0.1], blurAmount: [0, 100, 1, "%"], panelOpacity: [0, 1, 0.05, "%"], widgetOpacity: [0, 1, 0.05, "%"], componentOpacity: [0, 1, 0.05, "%"],
        mediaPlayerWaveThickness: [1, 10, 0.5, "px"], desktopAudioVisualizerBars: [4, 64, 1], desktopAudioVisualizerShapeSize: [8, 60, 1, "px"],
        desktopAudioVisualizerLineThickness: [1, 16, 0.5, "px"], desktopAudioVisualizerSpacing: [0, 40, 1, "px"], desktopAudioVisualizerRadius: [20, 150, 1, "px"],
        flickDeceleration: [100, 10000, 100], maximumFlickVelocity: [500, 20000, 100], radiusAmount: [0, 1, 0.05, "%"], currentBrightness: [0, 1, 0.05, "%"]
    }[key]
    if (r) return r
    if (/opacity/i.test(key)) return [0, 1, 0.05, "%"]
    if (/^(radius|spacing|padding)/.test(key)) return [0, 50, 1, "px"]
    if (/Scale/.test(key)) return [0.1, 2, 0.05, "×"]
    if (/Rows|Columns/.test(key)) return [1, 20, 1]
    if (/Offset[XY]$/.test(key)) return [-500, 500, 1, "px"]
    if (/AnchorCurve$/.test(key)) return [0, 20, 1]
    return null
}
function puffyGroup(key) {
    if (key === "clockPillMode" || key === "controlCenterGrid" || key === "panelStyle" || key === "pillPosition" || /^(spacing|padding)/.test(key)) return "Layout"
    if (/^wallpaperMask/.test(key)) return "Wallpaper mask"
    if (/^clock/.test(key)) return "Clock pill"
    if (/^media/.test(key)) return "Control centre"
    if (/^overview/.test(key)) return "Overview"
    if (/^radius/.test(key) || /^font/.test(key) || ["cornerPower", "blurAmount", "panelOpacity", "componentOpacity", "componentColors"].indexOf(key) >= 0) return "Theme"
    if (key === "flickDeceleration" || key === "maximumFlickVelocity") return "Scrolling"
    return "General"
}
// the desktop widgets every shell shows: Settings app → Widgets, a group each ("" for the rest).
// The media player widget is Puffy's control-center player, so its look styles both; the
// control center's own layout (mediaPlayerExpandOverlaps) stays Puffy's.
function widgetGroup(key) {
    if (key === "widgetOpacity") return "Every widget"
    if (/^desktop(Icons|Folder)/.test(key)) return "Desktop icons"
    if (/^desktopClock|^clock(Shape|HandThickness|SecondHandStyle|Show)/.test(key)) return "Clock"
    if (/^desktopCalender/.test(key)) return "Calendar"
    if (/^desktopMediaPlayer/.test(key) || (/^mediaPlayer/.test(key) && key !== "mediaPlayerExpandOverlaps")) return "Media player"
    if (/^desktopSystemVitals/.test(key)) return "System vitals"
    if (/^desktopAudioVisualizer/.test(key)) return "Music visualizer"
    if (/^desktopWeather/.test(key)) return "Weather"
    if (/^desktopTodo/.test(key)) return "To-do list"
    if (/^desktopWater/.test(key)) return "Water"
    if (/^desktopBattery/.test(key)) return "Batteries"
    return ""
}
const WIDGETS = ["Every widget", "Desktop icons", "Clock", "Calendar", "Media player", "Music visualizer", "System vitals", "Weather", "To-do list", "Water", "Batteries"]
// a widget's anchor switch, then what it moves (sort is stable: the rest keep their order)
const ANCHOR_ORDER = id => ["AnchorEnabled", "AnchorCurve", "AnchorPoint"].findIndex(k => id.endsWith(k)) + 1
const WIDGET_SWITCH = /^desktop(Icons|Clock|Calender|MediaPlayer|SystemVitals|AudioVisualizer|Weather|Todo|Water|Battery)Enabled$/
const WIDGET_NAME = /^(desktop )?(clock|calender|media player|system vitals|audio visualizer)( widget)? /i
// not settings: history, internals, M3's reference curves (Motion has Puffy's curves), the preset
// store, the brightness Puffy keeps (state, not a choice), and its copies of Game mode (Hyprland's
// Game mode sets it, with Hyprland's own) and of Reduce motion (All shells sets it)
const PUFFY_SKIP = /^(_|notificationHistory|historyUpdated|historyChanged|m3|desktopAudioVisualizerPresets$|currentBrightness$|gameMode$|reduceMotion$)/

// (omniformis gives { key: value }; pairs work too)
function puffyItems(vars) {
    const out = []
    for (const p of Array.isArray(vars) ? vars : Object.entries(vars)) {
        const key = p[0], value = p[1]
        if (PUFFY_SKIP.test(key) || typeof value === "object") continue
        const widget = widgetGroup(key)
        const a = ANCHOR_TEXT[(/Anchor(Enabled|Curve|Point)$/.exec(key) || [""])[0]] || []
        const it = { id: key, label: PUFFY_TITLES[key] || a[0] || pretty(key), group: widget || puffyGroup(key), widget: widget !== "", common: /^overview/.test(key), value: value, help: PUFFY_HELP[key] || a[1] || "" }
        const choices = PUFFY_CHOICES[key] || (/AnchorPoint$/.test(key) ? ANCHORS : null)
        if (typeof value === "boolean") it.type = "bool"
        else if (choices) { it.type = "choice"; it.options = choices.indexOf(value) >= 0 ? choices : choices.concat([value]); it.optionLabels = it.options.map(o => PUFFY_WORDS[o] || pretty(o).replace(/^(\d+)\s*sided/i, "$1-sided").replace(/^(\d+)x(\d+)$/, "$1 × $2")) }
        else if (typeof value === "number") { it.type = "number"; ranged(it, puffyRange(key)) }
        else it.type = "text"
        if (PUFFY_HELPS[key]) it.helps = PUFFY_HELPS[key]
        const needs = PUFFY_NEEDS[key]
        if (needs) { it.needs = needs[0]; if (needs[1] !== undefined) it.needsValue = needs[1] }
        if (widget) {   // under the widget's own heading its name isn't repeated
            const l = WIDGET_SWITCH.test(key) ? "Show the " + widget.toLowerCase() : it.label.replace(WIDGET_NAME, "")
            it.label = l.charAt(0).toUpperCase() + l.slice(1)
        }
        out.push(it)
    }
    // the widgets in WIDGETS' order, each one's switch first
    const sorted = out.filter(i => !i.widget)
    for (const g of WIDGETS) {
        const own = out.filter(i => i.group === g)
        const sw = own.filter(i => WIDGET_SWITCH.test(i.id))
        // the rest only matter while the widget shows (SettingsList greys them out otherwise)
        sorted.push(...sw, ...own.filter(i => !WIDGET_SWITCH.test(i.id)).sort((a, b) => ANCHOR_ORDER(a.id) - ANCHOR_ORDER(b.id)).map(i => sw.length && !i.needs ? Object.assign(i, { needs: /Anchor(Curve|Point)$/.test(i.id) ? i.id.replace(/(Curve|Point)$/, "Enabled") : sw[0].id }) : i))
    }
    return sorted
}

// ── the apps' files: one value read out of its line, and written back on that line only ──
//   lua    config.<key> = <value>, a field of a table (config.window_padding = { left = 16 }),
//          or the family in wezterm.font('<family>')                             (WezTerm)
//   ini    key = value under [section]; a key not there is at its default, and is added
//          under its section                                                      (cava)
//   conf   key = value                                                            (btop)
//   jsonc  "key": value inside "<object>": { … }; only keys already there         (fastfetch)
//   toml   key = value before the first [table]; one not there is added at the top (Starship)
function _esc(s) { return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&") }
function _scalar(raw) {
    const t = String(raw).trim()
    let m = /^"((?:[^"\\]|\\.)*)"$/.exec(t) || /^'((?:[^'\\]|\\.)*)'$/.exec(t)
    if (m) return { value: m[1], quote: t.charAt(0) }
    if (t === "true" || t === "false") return { value: t === "true", quote: "" }
    if (/^-?\d+(\.\d+)?$/.test(t)) return { value: +t, quote: "" }
    return { value: t, quote: "" }
}
function _format(v, quote) {
    if (typeof v === "boolean") return v ? "true" : "false"
    if (typeof v === "number") return String(+(+v).toFixed(4))
    return quote ? quote + String(v).replace(new RegExp(_esc(quote), "g"), "\\" + quote) + quote : String(v)
}
// [start, end) of the braces after `at` (strings skipped)
function _block(text, at) {
    const open = text.indexOf("{", at)
    if (open < 0) return null
    let depth = 0, q = ""
    for (let i = open; i < text.length; i++) {
        const c = text[i]
        if (q) { if (c === "\\") i++; else if (c === q) q = ""; continue }
        if (c === '"' || c === "'") q = c
        else if (c === "{") depth++
        else if (c === "}" && --depth === 0) return [open, i + 1]
    }
    return null
}

// where a setting's value sits in the text: { start, end, raw } (the value's characters), or null
function locate(text, at) {
    let m
    if (at.kind === "lua") {
        m = new RegExp("^([ \\t]*config\\." + _esc(at.key) + "[ \\t]*=[ \\t]*)(.+?)([ \\t]*(--.*)?)$", "m").exec(text)
        return m ? { start: m.index + m[1].length, end: m.index + m[1].length + m[2].length, raw: m[2] } : null
    }
    if (at.kind === "lua-font") {
        m = /wezterm\.font\(\s*(['"])(.*?)\1/.exec(text)
        return m ? { start: m.index + m[0].length - m[2].length - 1 - 1, end: m.index + m[0].length, raw: m[1] + m[2] + m[1] } : null
    }
    if (at.kind === "lua-field") {
        const head = new RegExp("^[ \\t]*config\\." + _esc(at.table) + "[ \\t]*=[ \\t]*\\{", "m").exec(text)
        const b = head && _block(text, head.index)
        if (!b) return null
        const inner = text.slice(b[0], b[1])
        m = new RegExp("(\\b" + _esc(at.key) + "[ \\t]*=[ \\t]*)([^,}\\n]+?)([ \\t]*[,}\\n])").exec(inner)
        return m ? { start: b[0] + m.index + m[1].length, end: b[0] + m.index + m[1].length + m[2].length, raw: m[2] } : null
    }
    if (at.kind === "ini" || at.kind === "conf" || at.kind === "toml") {
        let section = "", pos = 0, inString = false
        for (const line of String(text).split("\n")) {
            const lineStart = pos
            pos += line.length + 1
            if (at.kind === "toml") {
                if ((line.match(/"""/g) || []).length % 2 === 1) { inString = !inString; continue }
                if (inString) continue
                if (/^\s*\[[^\]]+\]\s*$/.test(line)) return null
            }
            const head = /^\s*\[([^\]]+)\]\s*$/.exec(line)
            if (at.kind === "ini" && head) { section = head[1].trim(); continue }
            if (at.kind === "ini" && section !== at.section) continue
            m = new RegExp("^(\\s*" + _esc(at.key) + "\\s*=\\s*)(.*?)\\s*$").exec(line)
            if (m && !/^\s*[#;]/.test(line)) return { start: lineStart + m[1].length, end: lineStart + m[1].length + m[2].length, raw: m[2] }
        }
        return null
    }
    if (at.kind === "jsonc") {
        const head = new RegExp('"' + _esc(at.object) + '"\\s*:\\s*\\{').exec(text)
        const b = head && _block(text, head.index)
        if (!b) return null
        m = new RegExp('("' + _esc(at.key) + '"\\s*:\\s*)("(?:[^"\\\\]|\\\\.)*"|-?\\d+(?:\\.\\d+)?|true|false)').exec(text.slice(b[0], b[1]))
        return m ? { start: b[0] + m.index + m[1].length, end: b[0] + m.index + m[1].length + m[2].length, raw: m[2] } : null
    }
    return null
}

// a setting's value as the page shows it (its default when the file doesn't say)
function readSetting(text, s) {
    const hit = locate(text, s.at)
    if (!hit) return s.default
    const v = _scalar(hit.raw).value
    if (s.at.bools) return String(v) === s.at.bools[1]
    if (s.type === "number") return +v
    if (s.type === "choice" && s.options && typeof s.options[0] === "number") return +v
    return v
}

// the file with one setting changed (only its value's characters), or null if it can't be placed
function writeSetting(text, s, value) {
    const hit = locate(text, s.at)
    let quote = hit ? _scalar(hit.raw).quote : (s.at.quote || "")
    if (s.at.kind === "jsonc" && typeof value === "string") quote = '"'
    const out = s.at.bools ? s.at.bools[value ? 1 : 0] : _format(value, quote)
    if (hit) return text.slice(0, hit.start) + out + text.slice(hit.end)
    // not in the file yet: add it where its kind of file takes it
    const lines = String(text).split("\n")
    if (s.at.kind === "lua") {
        const r = lines.findIndex(l => /^\s*return\s+config\b/.test(l))
        if (r < 0) return null
        lines.splice(r, 0, "config." + s.at.key + " = " + out, "")
        return lines.join("\n")
    }
    if (s.at.kind === "ini") {
        const h = lines.findIndex(l => new RegExp("^\\s*\\[" + _esc(s.at.section) + "\\]\\s*$").test(l))
        if (h < 0) return text.replace(/\n*$/, "\n\n[" + s.at.section + "]\n" + s.at.key + " = " + out + "\n")
        lines.splice(h + 1, 0, s.at.key + " = " + out)
        return lines.join("\n")
    }
    if (s.at.kind === "conf") return text.replace(/\n*$/, "\n" + s.at.key + " = " + out + "\n")
    if (s.at.kind === "toml") {
        const h = lines.findIndex(l => /^"\$schema"\s*=/.test(l))
        lines.splice(h + 1, 0, s.at.key + " = " + out)
        return lines.join("\n")
    }
    return null
}

const lua = key => ({ kind: "lua", key: key })
const ini = (section, key, bools) => ({ kind: "ini", section: section, key: key, bools: bools })
// a value another can't go with (cava quits at once): what else has to change when `id` becomes `value`
function goesWith(app, id, value, valueOf) {
    if (app === "visualizer" && id === "orientation" && value === "horizontal" && valueOf("output_method") !== "noncurses") return { output_method: "noncurses" }
    if (app === "visualizer" && id === "output_method" && value !== "noncurses" && valueOf("orientation") === "horizontal") return { orientation: "bottom" }
    return {}
}
const conf = key => ({ kind: "conf", key: key })
const ONOFF = ["0", "1"]

// The apps, each a place in Settings. Their files are in the dotfiles (linked into ~/.config).
const APPS = {
    terminal: { name: "WezTerm", file: "config/wezterm/wezterm.lua", note: "WezTerm reloads this file by itself.", settings: [
        { id: "font", group: "Text", label: "Font", help: "The family WezTerm draws text in.", type: "text", at: { kind: "lua-font" } },
        { id: "font_size", group: "Text", label: "Font size", type: "number", min: 6, max: 32, step: 0.5, decimals: 1, unit: "pt", at: lua("font_size"), default: 12 },
        { id: "window_background_opacity", group: "Window", label: "Background opacity", help: "100 %: solid. Lower lets the desktop show through. With Hyprland → Window design on Solid it is always solid.", type: "number", min: 0, max: 1, step: 0.05, decimals: 2, percent: true, at: lua("window_background_opacity"), default: 1 },
        { id: "window_decorations", group: "Window", label: "Frame", help: "None: Hyprland draws the frame. Resize: a thin edge to resize from (Hyprland has its own, so it looks the same there).", type: "choice", options: ["NONE", "RESIZE", "TITLE | RESIZE"], optionLabels: ["None", "Resize", "Title and resize"], at: lua("window_decorations"), default: "NONE" },
        { id: "window_close_confirmation", group: "Window", label: "Ask before closing", type: "choice", options: ["NeverPrompt", "AlwaysPrompt"], optionLabels: ["Never", "Always"], at: lua("window_close_confirmation"), default: "AlwaysPrompt" },
        { id: "enable_wayland", group: "Window", label: "Native Wayland", help: "Off: WezTerm runs through XWayland.", type: "bool", at: lua("enable_wayland"), default: true },
        { id: "padding_left", group: "Padding", label: "Left", type: "number", min: 0, max: 64, step: 1, unit: "px", at: { kind: "lua-field", table: "window_padding", key: "left" }, default: 0 },
        { id: "padding_right", group: "Padding", label: "Right", type: "number", min: 0, max: 64, step: 1, unit: "px", at: { kind: "lua-field", table: "window_padding", key: "right" }, default: 0 },
        { id: "padding_top", group: "Padding", label: "Top", type: "number", min: 0, max: 64, step: 1, unit: "px", at: { kind: "lua-field", table: "window_padding", key: "top" }, default: 0 },
        { id: "padding_bottom", group: "Padding", label: "Bottom", type: "number", min: 0, max: 64, step: 1, unit: "px", at: { kind: "lua-field", table: "window_padding", key: "bottom" }, default: 0 },
        { id: "hide_tab_bar_if_only_one_tab", group: "Tabs", label: "Hide the tab bar with one tab", type: "bool", at: lua("hide_tab_bar_if_only_one_tab"), default: false },
        { id: "use_fancy_tab_bar", group: "Tabs", label: "Fancy tab bar", help: "Native-looking tabs. Off: the compact retro bar.", type: "bool", at: lua("use_fancy_tab_bar"), default: true },
        { id: "automatically_reload_config", group: "This file", label: "Reload when this file changes", type: "bool", at: lua("automatically_reload_config"), default: true }
    ] },
    visualizer: { name: "cava", file: "config/cava/config", note: "A cava that runs takes each change at once.", after: ["pkill", "-USR1", "cava"], settings: [
        { id: "framerate", group: "Drawing", label: "Frame rate", help: "Higher is smoother and costs more CPU.", type: "number", min: 1, max: 144, step: 1, unit: "fps", at: ini("general", "framerate"), default: 60 },
        { id: "bars", group: "Drawing", label: "Bars", help: "0: as many as fit.", type: "number", min: 0, max: 200, step: 1, at: ini("general", "bars"), default: 0 },
        { id: "bar_width", group: "Drawing", label: "Bar width", type: "number", min: 1, max: 20, step: 1, unit: "characters", at: ini("general", "bar_width"), default: 2 },
        { id: "bar_spacing", group: "Drawing", label: "Bar spacing", type: "number", min: 0, max: 10, step: 1, unit: "characters", at: ini("general", "bar_spacing"), default: 1 },
        { id: "sensitivity", group: "Drawing", label: "Sensitivity", type: "number", min: 10, max: 300, step: 5, unit: "%", at: ini("general", "sensitivity"), default: 100 },
        { id: "autosens", group: "Drawing", label: "Adjust sensitivity by itself", type: "bool", at: ini("general", "autosens", ONOFF), default: true },
        { id: "noise_reduction", group: "Smoothing", label: "Noise reduction", help: "Higher is smoother but slower to answer.", type: "number", min: 0, max: 100, step: 1, at: ini("smoothing", "noise_reduction"), default: 77 },
        { id: "monstercat", group: "Smoothing", label: "Monstercat smoothing", help: "Smooths between neighbouring bars.", type: "bool", at: ini("smoothing", "monstercat", ONOFF), default: false },
        { id: "waves", group: "Smoothing", label: "Waves", type: "bool", at: ini("smoothing", "waves", ONOFF), default: false },
        { id: "gravity", group: "Smoothing", label: "Gravity", help: "How fast the bars fall. 100: normal.", type: "number", min: 0, max: 500, step: 5, unit: "%", at: ini("smoothing", "gravity"), default: 100 },
        { id: "output_method", group: "Output", label: "Output", type: "choice", help: "How it draws in the terminal.", options: ["noncurses", "ncurses"], optionLabels: ["Straight to the terminal", "ncurses"], at: ini("output", "method"), default: "ncurses" },
        { id: "channels", group: "Output", label: "Channels", type: "choice", options: ["stereo", "mono"], optionLabels: ["Stereo", "Mono"], at: ini("output", "channels"), default: "stereo" },
        { id: "orientation", group: "Output", label: "Grows from", type: "choice", options: ["bottom", "top", "left", "right", "horizontal"], optionLabels: ["Bottom", "Top", "Left", "Right", "Middle"], help: "Middle needs Output: Straight to the terminal, and switches it on.", at: ini("output", "orientation"), default: "bottom" },
        { id: "input_method", group: "Input", label: "Audio from", type: "choice", options: ["pulse", "pipewire", "alsa", "fifo", "portaudio", "jack"], at: ini("input", "method"), default: "pulse" },
        { id: "source", group: "Input", label: "Source", help: "auto: the default output's monitor.", type: "text", at: ini("input", "source"), default: "auto" }
    ] },
    monitor: { name: "btop", file: "config/btop/btop.conf", note: "btop reads this when it starts, and writes it when you change settings inside it.", settings: [
        { id: "color_theme", group: "Look", label: "Theme", help: "Default, TTY, or a theme's name.", type: "text", at: conf("color_theme"), default: "Default" },
        { id: "theme_background", group: "Look", label: "Theme background", help: "Off: the terminal's own background shows.", type: "bool", at: conf("theme_background"), default: true },
        { id: "truecolor", group: "Look", label: "24-bit colour", type: "bool", at: conf("truecolor"), default: true },
        { id: "rounded_corners", group: "Look", label: "Rounded corners", type: "bool", at: conf("rounded_corners"), default: true },
        { id: "graph_symbol", group: "Look", label: "Graphs drawn with", type: "choice", options: ["braille", "block", "tty"], optionLabels: ["Braille", "Blocks", "TTY"], at: conf("graph_symbol"), default: "braille" },
        { id: "shown_boxes", group: "Look", label: "Boxes shown", help: "Any of cpu, mem, net, proc, gpu0…", type: "text", at: conf("shown_boxes"), default: "cpu mem net proc" },
        { id: "update_ms", group: "Updates", label: "Update every", type: "number", min: 100, max: 10000, step: 100, unit: "ms", at: conf("update_ms"), default: 2000 },
        { id: "background_update", group: "Updates", label: "Update in the background", type: "bool", at: conf("background_update"), default: true },
        { id: "vim_keys", group: "Keys", label: "Vim keys", help: "h j k l move around the lists.", type: "bool", at: conf("vim_keys"), default: false },
        { id: "proc_sorting", group: "Processes", label: "Sort by", type: "choice", options: ["pid", "program", "arguments", "threads", "user", "memory", "cpu direct", "cpu lazy"], optionLabels: ["PID", "Program", "Arguments", "Threads", "User", "Memory", "CPU (now)", "CPU (smoothed)"], at: conf("proc_sorting"), default: "cpu lazy" },
        { id: "proc_tree", group: "Processes", label: "As a tree", type: "bool", at: conf("proc_tree"), default: false },
        { id: "proc_gradient", group: "Processes", label: "Gradient", type: "bool", at: conf("proc_gradient"), default: true },
        { id: "proc_per_core", group: "Processes", label: "CPU share per core", type: "bool", at: conf("proc_per_core"), default: false },
        { id: "proc_mem_bytes", group: "Processes", label: "Memory in bytes", type: "bool", at: conf("proc_mem_bytes"), default: true },
        { id: "show_uptime", group: "CPU", label: "Uptime", type: "bool", at: conf("show_uptime"), default: true },
        { id: "check_temp", group: "CPU", label: "Temperatures", type: "bool", at: conf("check_temp"), default: true },
        { id: "temp_scale", group: "CPU", label: "Temperature in", type: "choice", options: ["celsius", "fahrenheit", "kelvin"], optionLabels: ["°C", "°F", "K"], at: conf("temp_scale"), default: "celsius" },
        { id: "show_cpu_freq", group: "CPU", label: "Frequency", type: "bool", at: conf("show_cpu_freq"), default: true },
        { id: "mem_graphs", group: "Memory and disks", label: "Memory graphs", type: "bool", at: conf("mem_graphs"), default: true },
        { id: "show_swap", group: "Memory and disks", label: "Swap", type: "bool", at: conf("show_swap"), default: true },
        { id: "show_disks", group: "Memory and disks", label: "Disks", type: "bool", at: conf("show_disks"), default: true },
        { id: "only_physical", group: "Memory and disks", label: "Physical disks only", type: "bool", at: conf("only_physical"), default: true }
    ] },
    fetch: { name: "fastfetch", file: "config/fastfetch/config.jsonc", note: "Read every time fastfetch runs.", settings: [
        { id: "logo_type", group: "Logo", label: "Logo", type: "choice", options: ["auto", "builtin", "small", "file", "file-raw", "kitty", "sixel", "chafa", "none"], at: { kind: "jsonc", object: "logo", key: "type" }, default: "auto" },
        { id: "logo_source", group: "Logo", label: "From", help: "A logo's name, or a file for the file kinds.", type: "text", at: { kind: "jsonc", object: "logo", key: "source" } },
        { id: "logo_width", group: "Logo", label: "Width", help: "For a picture as the logo; a drawn one keeps its own size.", type: "number", min: 1, max: 80, step: 1, unit: "characters", at: { kind: "jsonc", object: "logo", key: "width" } },
        { id: "logo_height", group: "Logo", label: "Height", help: "For a picture as the logo; a drawn one keeps its own size.", type: "number", min: 1, max: 80, step: 1, unit: "lines", at: { kind: "jsonc", object: "logo", key: "height" } },
        { id: "display_color", group: "Text", label: "Key colour", help: "A colour name (cyan, magenta…) or an escape code.", type: "text", at: { kind: "jsonc", object: "display", key: "color" } }
    ] },
    prompt: { name: "Starship", file: "config/starship.toml", note: "Read by every new prompt.", settings: [
        { id: "add_newline", group: "Prompt", label: "A blank line before each prompt", type: "bool", at: { kind: "toml", key: "add_newline" }, default: true },
        { id: "command_timeout", group: "Prompt", label: "Command timeout", help: "How long a module's command may run before it's skipped.", type: "number", min: 100, max: 5000, step: 50, unit: "ms", at: { kind: "toml", key: "command_timeout" }, default: 500 },
        { id: "scan_timeout", group: "Prompt", label: "Scan timeout", help: "How long the folder may be scanned for what's in it.", type: "number", min: 10, max: 1000, step: 10, unit: "ms", at: { kind: "toml", key: "scan_timeout" }, default: 30 },
        { id: "palette", group: "Colours", label: "Palette", help: "The colour palette by name (colors: the theme's).", type: "text", at: { kind: "toml", key: "palette", quote: '"' } }
    ] }
}

// an app's settings as SettingsList draws them, read out of its file's text
function appItems(app, text) {
    return APPS[app].settings.map(s => {
        const it = Object.assign({}, s)
        delete it.at
        it.value = readSetting(text, s)
        if (it.type === "number" && it.decimals === undefined) it.decimals = decimalsOf(it.step || 1)
        if (it.value === undefined) it.value = it.type === "bool" ? false : it.type === "number" ? (it.min || 0) : ""
        return it
    })
}
function appSetting(app, id) { return APPS[app].settings.find(s => s.id === id) || null }
