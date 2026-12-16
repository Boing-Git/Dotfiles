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
    if (r[3]) item.unit = r[3]
    return item
}

// ── Hyprland ──
const HYPR_RANGES = {
    gaps_in: [0, 50, 1, "px"], gaps_out: [0, 100, 1, "px"], singleWindowGapsOut: [0, 100, 1, "px"], border_size: [0, 20, 1, "px"],
    rounding: [0, 50, 1, "px"], rounding_power: [1, 10, 0.5], active_opacity: [0, 1, 0.05], inactive_opacity: [0, 1, 0.05],
    shadow_range: [0, 100, 1, "px"], shadow_render_power: [1, 4, 1], blur_size: [0, 20, 1], blur_passes: [0, 10, 1],
    blur_vibrancy: [0, 1, 0.05], gesture_fingers: [3, 5, 1], env_xcursor_size: [16, 64, 2, "px"], env_hyprcursor_size: [16, 64, 2, "px"],
    sensitivity: [-1, 1, 0.05], MasterSize: [0.1, 0.9, 0.05], ScrollingColumnWidth: [0.1, 1, 0.05], env_qt_scale_factor: [0.5, 3, 0.25]
}
const HYPR_CHOICES = {
    vrr: { options: [0, 1, 2], labels: ["Off", "On", "Fullscreen"] },
    follow_mouse: { options: [0, 1, 2, 3], labels: ["Off", "Always", "Loose", "Click"] },
    force_default_wallpaper: { options: [-1, 0, 1, 2], labels: ["Random", "Off", "1", "2"] },
    gesture_direction: { options: ["vertical", "horizontal", "both", "all", "none"] },
    LowSpec: { options: ["auto", "on", "off"] }
}
const HYPR_LABELS = {
    MM: "Main modifier", SM: "Second modifier", TM: "Third modifier", QM: "Fourth modifier",
    AnimateStyle: "Animation style", SysInfo: "System info app", Term: "Terminal", kb_options: "Keyboard options",
    KeyboardLayout: "Keyboard layout", LowSpec: "Low-spec mode", GameMode: "Game mode", vrr: "Variable refresh rate",
    env_qt_scale_factor: "Qt scale factor", env_xcursor_size: "X cursor size", env_hyprcursor_size: "Hyprland cursor size",
    groupBar: "Group bar", vimkeys: "Vim keys", windowOpacity: "Window rule opacity", liquidGlass: "Liquid glass",
    liquidGlassPreset: "Liquid glass preset", xwayland_force_zero_scaling: "XWayland: no scaling",
    xwayland_use_nearest_neighbor: "XWayland: nearest-neighbour scaling", allow_session_lock_restore: "Restore the lock after a crash",
    session_lock_xray: "Lock grows over the desktop", disable_hyprland_logo: "Hide Hyprland's logo",
    enableSingleWindowGaps: "Gaps round a single window", enableSpecialWorkspaceGaps: "Gaps on the special workspace",
    singleWindowGapsOut: "Single window's outer gap", touchpad_natural_scroll: "Touchpad natural scroll"
}

// "Select layout (\"Scrolling\", \"Dwindle\")": the choices written into the help, and the help without them
function choicesIn(help) {
    const m = /\(\s*("[^"]*"(?:\s*,\s*"[^"]*")+)\s*\)/.exec(String(help))
    if (!m) return null
    return { options: m[1].split(",").map(s => s.trim().replace(/^"|"$/g, "")), help: String(help).replace(m[0], "").replace(/\s+([.,:;])/g, "$1").replace(/\s{2,}/g, " ").trim() }
}
function helpText(help) {
    const h = String(help || "").replace(/^Set (the )?/, "").replace(/^Enable /, "")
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
        const it = { id: x.key, label: HYPR_LABELS[x.key] || pretty(x.key), group: sentence(x.category || "General"), value: x.value, help: helpText(x.help) }
        const named = HYPR_CHOICES[x.key], written = choicesIn(x.help)
        if (x.type === "bool") it.type = "bool"
        else if (named) { it.type = "choice"; it.options = named.options; it.optionLabels = named.labels }
        else if (x.enums && x.enums.length) { it.type = "choice"; it.options = x.enums; if (written) it.help = helpText(written.help) }
        else if (written) { it.type = "choice"; it.options = written.options; it.help = helpText(written.help) }
        else if (x.type === "number") { it.type = "number"; ranged(it, HYPR_RANGES[x.key]) }
        else it.type = "text"
        if (it.type === "choice" && it.options.indexOf(it.value) < 0 && it.value !== undefined) it.options = it.options.concat([it.value])
        if (it.type === "choice" && !it.optionLabels) it.optionLabels = it.options.map(o => typeof o === "string" ? pretty(o) : String(o))
        it.help = useful(it.help, it.label)
        return it
    })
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
            ranged(it, [lo, hi, whole ? 1 : (hi - lo <= 2 ? 0.01 : 0.1)])
        } else it.type = "text"
        return it
    })
}

// ── Puffy (omniformis qs list --json: { key: value }) ── its titles and help are the ones
// Puffy's old settings page used
const PUFFY_TITLES = {
    "clockShape": "Desktop clock outline shape",
    "clockDateShape": "Clock pill date badge shape",
    "clockDateBadgeColor": "Clock pill date badge color",
    "clockShowTicks": "Show minute ticks",
    "clockShowCenterDot": "Show center dot pivot",
    "clockShowDate": "Show orbiting date",
    "clockSecondHandStyle": "Second hand style",
    "clockHandThickness": "Clock hand thickness",
    "wallpaperMaskShape": "Wallpaper mask shape",
    "wallpaperMaskScale": "Wallpaper mask scale",
    "wallpaperMaskColor": "Wallpaper mask color",
    "wallpaperMaskEnabled": "Enable wallpaper mask",
    "wallpaperMaskOffsetX": "Wallpaper mask X offset",
    "wallpaperMaskOffsetY": "Wallpaper mask Y offset",
    "controlCenterGrid": "Control centre grid",
    "mediaPlayerShape": "Media player widget shape",
    "mediaPlayerArtScale": "Media player art scale",
    "mediaPlayerArtOffsetX": "Media player art X offset",
    "mediaPlayerArtOffsetY": "Media player art Y offset",
    "mediaPlayerWaveThickness": "Media player wave thickness",
    "mediaPlayerOrientation": "Orientation",
    "mediaPlayerLyricsExpansion": "Lyrics direction",
    "mediaPlayerLyricsAutoScroll": "Auto scroll",
    "mediaPlayerExpandOverlaps": "Overlay mode (No layout push)",
    "desktopMediaPlayerAnchorExpandFix": "Lock anchor position on expand",
    "desktopAudioVisualizerShape": "Audio visualizer bar shape",
    "desktopAudioVisualizerShapeMode": "Audio visualizer bar shape mode",
    "desktopAudioVisualizerColorMode": "Audio visualizer color mode",
    "desktopAudioVisualizerColor": "Audio visualizer custom color",
    "desktopAudioVisualizerGradientStart": "Audio visualizer gradient start color",
    "desktopAudioVisualizerGradientEnd": "Audio visualizer gradient end color",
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
    "reduceMotion": "Reduce motion",
    "reduceTransparency": "Reduce transparency",
    "animationDuration": "Master animation duration",
    "flickDeceleration": "Scroll deceleration rate",
    "maximumFlickVelocity": "Max scroll velocity",
    "blurAmount": "Window blur intensity",
    "panelOpacity": "Main panel opacity",
    "componentOpacity": "Inner component opacity",
    "radiusAmount": "Window corner radius scale",
    "cornerPower": "Window corner curve power (Squircle)",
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
    "active_opacity": "Active window opacity",
    "inactive_opacity": "Inactive window opacity",
    "windowOpacity": "Global window opacity",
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
    "clockShowTicks": "Display hour dial tick marks around the perimeter of the analog clock widget.",
    "clockShowCenterDot": "Render the prominent decorative center pin dot on the analog clock hands.",
    "clockShape": "Select the Material 3 expressive silhouette shape for the desktop clock container.",
    "clockDateShape": "Select the Material 3 shape for the date badge in the panel clock pill.",
    "clockDateBadgeColor": "Choose the theme color used to fill the date and month badges in the panel clock pill.",
    "wallpaperMaskShape": "Select the geometric clipping cutout shape applied to the wallpaper background.",
    "wallpaperMaskScale": "Scale zoom factor for the wallpaper cutout mask geometry.",
    "wallpaperMaskColor": "Solid tint background color visible around the perimeter of the masked wallpaper.",
    "wallpaperMaskEnabled": "Toggle the expressive Material 3 clipping mask over the desktop wallpaper.",
    "wallpaperMaskOffsetX": "Horizontal X-axis pixel shift for positioning the wallpaper clipping mask.",
    "wallpaperMaskOffsetY": "Vertical Y-axis pixel shift for positioning the wallpaper clipping mask.",
    "mediaPlayerShape": "Select the Material 3 cutout shape contour for the desktop audio player widget.",
    "mediaPlayerArtScale": "Scale zoom factor for album artwork displayed inside the desktop audio player.",
    "mediaPlayerArtOffsetX": "Horizontal X-axis pixel shift for positioning the album artwork.",
    "mediaPlayerArtOffsetY": "Vertical Y-axis pixel shift for positioning the album artwork.",
    "mediaPlayerWaveThickness": "Thickness of the wavy timeline stroke inside the media player widget.",
    "mediaPlayerOrientation": "Choose between a Horizontal or Vertical layout for the Media Player.",
    "mediaPlayerLyricsExpansion": "Direction in which the media player expands to show lyrics.",
    "mediaPlayerLyricsAutoScroll": "Enable automatic scrolling and active line highlighting for synchronized lyrics.",
    "desktopMediaPlayerAnchorExpandFix": "Prevent desktop media player anchor from shifting position when expanded.",
    "desktopAudioVisualizerShape": "The shape of each individual bar itself (what each little glyph looks like) — not where the bars are positioned. Only used when Bar Shape Mode is Single. Has no effect in Lines mode, which has no per-bar shapes.",
    "desktopAudioVisualizerShapeMode": "Single uses the one Bar Shape for every bar; All Shapes cycles every bar through the full set of M3 shapes instead. Has no effect in Lines mode.",
    "desktopAudioVisualizerColorMode": "Theme uses the shell's own accent gradient, warming toward louder bars. Custom paints every bar a single flat color. Gradient fills each shape with a two-color blend.",
    "desktopAudioVisualizerColor": "The color used for every bar when Color Mode is set to Custom. Has no effect otherwise.",
    "desktopAudioVisualizerGradientStart": "The first color of the two-color gradient painted across each shape when Color Mode is set to Gradient.",
    "desktopAudioVisualizerGradientEnd": "The second color of the two-color gradient painted across each shape when Color Mode is set to Gradient.",
    "desktopAudioVisualizerLayout": "Arrange the visualizer's bars in a horizontal Linear row, spread around an outline in Circular mode, fill a square matrix cropped to a shape's silhouette in Grid mode, or connect every bar's peak into one continuous stroked line in Lines mode — a classic spectrum-line look with no individual shapes.",
    "desktopAudioVisualizerLineArrangement": "Only used in Lines mode. Row draws the connected line flat, like Linear's bars would sit. Shape traces it around Position Shape's outline instead — the same outline Circular's shapes sit on — as a closed loop that pulses outward with the beat.",
    "desktopAudioVisualizerPositionShape": "In Circular mode, the outline the bars are spread around and pulse outward from. In Grid mode, the silhouette the whole matrix is cropped to instead — a Circle for a round viewport, or an organic M3 shape (like one of the Cookies) for a wobbly, not-quite-round edge. Has no effect in Linear or Lines mode.",
    "desktopAudioVisualizerShapeSize": "Size in pixels of each individual shape in the audio visualizer.",
    "desktopAudioVisualizerLineThickness": "Stroke width in pixels of the connected line in Lines mode. Has no effect in Linear, Circular or Grid mode.",
    "desktopAudioVisualizerLineMirror": "Folds the data in half and plays it back out, so bass sits at both ends of the row and treble meets in the middle — a symmetric, two-channel look. Only used in Lines mode's Row arrangement; has no effect on the Shape arrangement's closed loop.",
    "desktopAudioVisualizerLineDirection": "Which way the row reads, including rotating it onto a vertical column (Top to Bottom / Bottom to Top). Only used in Lines mode's Row arrangement; has no effect on the Shape arrangement's closed loop.",
    "desktopAudioVisualizerSpacing": "Gap in pixels between neighboring shapes in the audio visualizer.",
    "desktopAudioVisualizerRadius": "In Circular mode, the overall radius of the outline the shapes sit on. In Grid mode, how far a shape gets pushed out of its cell on a loud beat — turn it up for a more energetic matrix, down to keep it settled. Has no effect in Linear or Lines mode.",
    "desktopAudioVisualizerPresets": "Save the current shape, layout, size, spacing and radius as a named preset, and reapply or delete saved ones.",
    "gameMode": "The Quickshell half of Game Mode — hides every desktop widget (clock, calendar, media player, system vitals, audio visualizer) and fully stops their polling and subprocesses instead of just pausing their animations, drops panel and card corners to lighter 4x anti-aliasing, and turns off translucency. Toggling the main Game Mode switch (under System & Apps) sets this automatically and restarts the shell to apply it; this one only exists to flip it on its own, without touching Hyprland's side.",
    "reduceMotion": "Skips the shell's corner-rounding and shape-morph animations instead of playing them, for anyone motion-sensitive or who just wants the UI to snap instantly. Unlike Game Mode, nothing is hidden and nothing stops polling — only the animated transitions themselves are removed.",
    "reduceTransparency": "Forces card, panel and widget backgrounds fully opaque instead of blending them against whatever's behind them, for readability on busy wallpapers or just a flatter, higher-contrast look. Overrides the Global Style choice back to opaque without changing which one is selected (Solid / Translucent). Does not currently affect the separate Hyprland Liquid Glass plugin.",
    "animationDuration": "Master transition duration in milliseconds for interface micro-animations.",
    "flickDeceleration": "Friction rate applied when coasting through scrollable UI flick views.",
    "maximumFlickVelocity": "Maximum speed velocity clamp for touch and mouse scroll swiping.",
    "blurAmount": "Gaussian background blur radius applied behind translucent shell elements and windows.",
    "panelOpacity": "Global opacity level for main background panels and floating windows.",
    "componentOpacity": "Global opacity level for interactive components and lists inside panels.",
    "radiusAmount": "Master multiplication ratio applied to window and container corner roundings.",
    "cornerPower": "Adjusts corner curvature (2.0 = standard circle, >2.0 = squircle/super-ellipse).",
    "fontWeight": "Variable font weight or static font weight matching (100 to 900).",
    "fontItalic": "Enable italic font style for the primary interface typography.",
    "fontRounding": "Variable font rounding axis (ROND) for softer typography contours.",
    "fontGrading": "Variable font grading axis (GRAD) for modifying visual weight without affecting text flow.",
    "fontBaselineEnabled": "Make font weight, grade, and round settings act as a global additive baseline, preserving semantic boldness.",
    "pillPosition": "Select the edge of the display monitor where the shell control bar is docked.",
    "clockPillMode": "Configure clock pill behavior: Always Visible (reserves exclusive screen margin so windows stay clear), Dodge Windows (visible on empty screen, automatically hides when windows overlap/push it like in KDE), or Auto Hide (reveals on hover).",
    "panelStyle": "Choose between Floating, Attached (flush), or Framed shell bar geometry.",
    "gaps_in": "Spacing distance in pixels between adjacent tiled windows on the workspace.",
    "gaps_out": "Spacing distance in pixels between tiled windows and the outer display monitor screen edge.",
    "border_size": "Thickness in pixels of the colored focus outline ring surrounding windows.",
    "rounding": "Radius in pixels for window frame corner curves.",
    "rounding_power": "Super-ellipse curvature exponent controlling squished rounded corner smoothness.",
    "active_opacity": "Translucency alpha level applied to currently focused active application windows.",
    "inactive_opacity": "Translucency alpha level applied to background unfocused application windows.",
    "follow_mouse": "Determine whether input focus automatically changes to the window directly beneath the pointer.",
    "sensitivity": "Hardware input multiplier scaling pointer movement speed and sensitivity.",
    "touchpad_natural_scroll": "Invert vertical scroll direction on touchpads to mimic direct touch dragging.",
    "force_default_wallpaper": "Control display of standard anime backgrounds when starting the Hyprland compositor.",
    "gesture_direction": "Direction axes monitored when swiping with multi-touch workspace transitions.",
    "AnimateStyle": "Active motion choreography flavor defining easing mechanics and window transitions.",
    "Layout": "Tiling layout algorithm arranging windows (Dwindle, Master, Scrolling, Monocle, or Infinite: windows float on a canvas you pan).",
    "radiusSmall": "Configure the small rounding radius applied to minor UI components.",
    "radiusMedium": "Configure the medium rounding radius applied to standard UI components.",
    "radiusLarge": "Configure the large rounding radius applied to prominent UI containers.",
    "radiusExtraLarge": "Configure the extra-large rounding radius applied to major interface elements.",
    "spacingSmall": "Configure the small spacing gap between closely related elements.",
    "spacingMedium": "Configure the medium spacing gap between standard elements.",
    "spacingLarge": "Configure the large spacing gap between distinct sections.",
    "paddingSmall": "Configure the small internal padding for minor UI components.",
    "paddingMedium": "Configure the medium internal padding for standard UI components.",
    "paddingLarge": "Configure the large internal padding for major UI containers."
}

const SHAPES = ["Circle", "Square", "Slanted", "Arch", "Flag", "Arrow", "Semicircle", "Oval", "Pill", "Triangle", "Diamond", "Clamshell", "Pentagon", "Gem", "VerySunny", "Sunny", "4SidedCookie", "6SidedCookie", "7SidedCookie", "9SidedCookie", "12SidedCookie", "GhostIsh", "4LeafClover", "8LeafClover", "Burst", "SoftBurst", "Boom", "SoftBoom", "Flower", "Puffy", "PuffyDiamond", "PixelCircle", "PixelTriangle", "Bun", "Heart"]
const CLOCK_SHAPES = ["Circle", "Square", "VerySunny", "Sunny", "4SidedCookie", "6SidedCookie", "7SidedCookie", "9SidedCookie", "12SidedCookie", "SoftBurst", "SoftBoom", "Flower", "Puffy", "Bun"]
const ROLES = ["primary", "secondary", "tertiary", "surface_variant", "error", "background"]
const PUFFY_CHOICES = {
    wallpaperMaskShape: SHAPES, mediaPlayerShape: SHAPES, desktopAudioVisualizerShape: SHAPES, desktopAudioVisualizerPositionShape: SHAPES,
    clockShape: CLOCK_SHAPES, clockDateShape: CLOCK_SHAPES, 
    wallpaperMaskColor: ["transparent"].concat(ROLES), clockDateBadgeColor: ["transparent"].concat(ROLES),
    desktopAudioVisualizerColor: ROLES, desktopAudioVisualizerGradientStart: ROLES, desktopAudioVisualizerGradientEnd: ROLES,
    clockSecondHandStyle: ["Orbiting Dot", "Traditional Line", "Hidden"],
    mediaPlayerOrientation: ["Horizontal", "Vertical"], mediaPlayerLyricsExpansion: ["Horizontal", "Vertical"],
    panelStyle: ["Floating", "Attached", "Framed"], clockPillMode: ["Always Visible", "Dodge Windows", "Auto Hide"],
    pillPosition: ["Top", "Bottom", "Left", "Right"], controlCenterGrid: ["3x3", "3x4", "4x3", "4x4", "4x5", "5x3", "5x4", "6x3"], liquidGlassPreset: ["glass", "apple", "clear", "contrasted"],
    desktopAudioVisualizerLayout: ["Linear", "Circular", "Grid", "Lines"], desktopAudioVisualizerLineArrangement: ["Row", "Shape"],
    desktopAudioVisualizerShapeMode: ["Single", "All Shapes"], desktopAudioVisualizerColorMode: ["Theme", "Custom", "Gradient"],
    desktopAudioVisualizerLineDirection: ["Left to Right", "Right to Left", "Top to Bottom", "Bottom to Top"]
}
const ANCHORS = ["TopLeft", "TopCenter", "TopRight", "MiddleLeft", "Center", "MiddleRight", "BottomLeft", "BottomCenter", "BottomRight"]
function puffyRange(key) {
    const r = {
        clockHandThickness: [2, 24, 1, "px"], fontWeight: [100, 1000, 100], fontRounding: [0, 100, 1], fontGrading: [-200, 150, 1],
        cornerPower: [2, 10, 0.1], blurAmount: [0, 100, 1], panelOpacity: [0, 1, 0.05], componentOpacity: [0, 1, 0.05],
        mediaPlayerWaveThickness: [1, 10, 0.5, "px"], desktopAudioVisualizerBars: [4, 64, 1], desktopAudioVisualizerShapeSize: [8, 60, 1, "px"],
        desktopAudioVisualizerLineThickness: [1, 16, 0.5, "px"], desktopAudioVisualizerSpacing: [0, 40, 1, "px"], desktopAudioVisualizerRadius: [20, 150, 1, "px"],
        flickDeceleration: [100, 10000, 100], maximumFlickVelocity: [500, 20000, 100], radiusAmount: [0, 1, 0.05], currentBrightness: [0, 1, 0.05]
    }[key]
    if (r) return r
    if (/opacity/i.test(key)) return [0, 1, 0.05]
    if (/^(radius|spacing|padding)/.test(key)) return [0, 50, 1, "px"]
    if (/Scale/.test(key)) return [0.1, 2, 0.05]
    if (/Rows|Columns/.test(key)) return [1, 20, 1]
    if (/Offset[XY]$/.test(key)) return [-500, 500, 1, "px"]
    if (/AnchorCurve$/.test(key)) return [0, 20, 1]
    return null
}
function puffyGroup(key) {
    if (key === "reduceMotion" || key === "reduceTransparency") return "Accessibility"
    if (key === "clockPillMode" || key === "controlCenterGrid" || key === "panelStyle" || key === "pillPosition" || /^(spacing|padding)/.test(key)) return "Layout"
    if (/^(desktop|clock|media|overview)/.test(key) || /wallpaper|mask/i.test(key)) return "Desktop"
    if (/^radius/.test(key) || /^font/.test(key) || ["cornerPower", "blurAmount", "panelOpacity", "componentOpacity", "liquidGlassPreset"].indexOf(key) >= 0) return "Theme"
    if (key === "flickDeceleration" || key === "maximumFlickVelocity") return "Scrolling"
    if (/^gameLibrary/.test(key)) return "Game library"
    return "General"
}
// the desktop widgets every shell shows: Settings app → Widgets, a group each ("" for the rest).
// The media player widget is Puffy's control-center player, so its look styles both; the
// control center's own layout (mediaPlayerExpandOverlaps) stays Puffy's.
function widgetGroup(key) {
    if (/^desktopClock|^clock(Shape|HandThickness|SecondHandStyle|Show)/.test(key)) return "Clock"
    if (/^desktopCalender/.test(key)) return "Calendar"
    if (/^desktopMediaPlayer/.test(key) || (/^mediaPlayer/.test(key) && key !== "mediaPlayerExpandOverlaps")) return "Media player"
    if (/^desktopSystemVitals/.test(key)) return "System vitals"
    if (/^desktopAudioVisualizer/.test(key)) return "Music visualizer"
    return ""
}
const WIDGETS = ["Clock", "Calendar", "Media player", "Music visualizer", "System vitals"]
// a widget's anchor switch, then what it moves (sort is stable: the rest keep their order)
const ANCHOR_ORDER = id => ["AnchorEnabled", "AnchorPoint", "AnchorCurve"].findIndex(k => id.endsWith(k)) + 1
const WIDGET_SWITCH = /^desktop(Clock|Calender|MediaPlayer|SystemVitals|AudioVisualizer)Enabled$/
const WIDGET_NAME = /^(desktop )?(clock|calender|media player|system vitals|audio visualizer)( widget)? /i
// not settings: history, internals, M3's reference curves (Motion has Puffy's curves), the preset
// store, the brightness Puffy keeps (state, not a choice), and its copy of Game mode (Hyprland's
// Game mode sets it, with Hyprland's own)
const PUFFY_SKIP = /^(_|notificationHistory|historyUpdated|historyChanged|m3|desktopAudioVisualizerPresets$|currentBrightness$|gameMode$)/

// (omniformis gives { key: value }; pairs work too)
function puffyItems(vars) {
    const out = []
    for (const p of Array.isArray(vars) ? vars : Object.entries(vars)) {
        const key = p[0], value = p[1]
        if (PUFFY_SKIP.test(key) || typeof value === "object") continue
        const widget = widgetGroup(key)
        const it = { id: key, label: PUFFY_TITLES[key] || pretty(key), group: widget || puffyGroup(key), widget: widget !== "", value: value, help: PUFFY_HELP[key] || "" }
        const choices = PUFFY_CHOICES[key] || (/AnchorPoint$/.test(key) ? ANCHORS : null)
        if (typeof value === "boolean") it.type = "bool"
        else if (choices) { it.type = "choice"; it.options = choices.indexOf(value) >= 0 ? choices : choices.concat([value]); it.optionLabels = it.options.map(o => pretty(o).replace(/^(\d+)\s*sided/i, "$1-sided").replace(/^(\d+)x(\d+)$/, "$1 × $2")) }
        else if (typeof value === "number") { it.type = "number"; ranged(it, puffyRange(key)) }
        else it.type = "text"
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
        sorted.push(...sw, ...own.filter(i => !WIDGET_SWITCH.test(i.id)).sort((a, b) => ANCHOR_ORDER(a.id) - ANCHOR_ORDER(b.id)).map(i => sw.length ? Object.assign(i, { needs: /Anchor(Curve|Point)$/.test(i.id) ? i.id.replace(/(Curve|Point)$/, "Enabled") : sw[0].id }) : i))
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
const conf = key => ({ kind: "conf", key: key })
const ONOFF = ["0", "1"]

// The apps, each a place in Settings. Their files are in the dotfiles (linked into ~/.config).
const APPS = {
    terminal: { name: "WezTerm", file: "wezterm/wezterm.lua", note: "WezTerm reloads this file by itself.", settings: [
        { id: "font", group: "Text", label: "Font", help: "The family WezTerm draws text in.", type: "text", at: { kind: "lua-font" } },
        { id: "font_size", group: "Text", label: "Font size", type: "number", min: 6, max: 32, step: 0.5, decimals: 1, unit: "pt", at: lua("font_size"), default: 12 },
        { id: "window_background_opacity", group: "Window", label: "Background opacity", help: "1: solid. Lower lets the desktop show through, blurred by Hyprland.", type: "number", min: 0, max: 1, step: 0.05, decimals: 2, at: lua("window_background_opacity"), default: 1 },
        { id: "window_decorations", group: "Window", label: "Frame", help: "None: Hyprland draws the frame. Resize: a thin edge to resize from.", type: "choice", options: ["NONE", "RESIZE", "TITLE | RESIZE"], optionLabels: ["None", "Resize", "Title and resize"], at: lua("window_decorations"), default: "NONE" },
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
    visualizer: { name: "cava", file: "cava/config", note: "cava reads this when it starts.", settings: [
        { id: "framerate", group: "Drawing", label: "Frame rate", help: "Higher is smoother and costs more CPU.", type: "number", min: 1, max: 144, step: 1, unit: "fps", at: ini("general", "framerate"), default: 60 },
        { id: "bars", group: "Drawing", label: "Bars", help: "0: as many as fit.", type: "number", min: 0, max: 200, step: 1, at: ini("general", "bars"), default: 0 },
        { id: "bar_width", group: "Drawing", label: "Bar width", type: "number", min: 1, max: 20, step: 1, unit: "chars", at: ini("general", "bar_width"), default: 2 },
        { id: "bar_spacing", group: "Drawing", label: "Bar spacing", type: "number", min: 0, max: 10, step: 1, unit: "chars", at: ini("general", "bar_spacing"), default: 1 },
        { id: "sensitivity", group: "Drawing", label: "Sensitivity", type: "number", min: 10, max: 300, step: 5, unit: "%", at: ini("general", "sensitivity"), default: 100 },
        { id: "autosens", group: "Drawing", label: "Adjust sensitivity by itself", type: "bool", at: ini("general", "autosens", ONOFF), default: true },
        { id: "noise_reduction", group: "Smoothing", label: "Noise reduction", help: "Higher is smoother but slower to answer.", type: "number", min: 0, max: 100, step: 1, at: ini("smoothing", "noise_reduction"), default: 77 },
        { id: "monstercat", group: "Smoothing", label: "Monstercat smoothing", help: "Smooths between neighbouring bars.", type: "bool", at: ini("smoothing", "monstercat", ONOFF), default: false },
        { id: "waves", group: "Smoothing", label: "Waves", type: "bool", at: ini("smoothing", "waves", ONOFF), default: false },
        { id: "gravity", group: "Smoothing", label: "Gravity", help: "How fast the bars fall. 100: normal.", type: "number", min: 0, max: 500, step: 5, unit: "%", at: ini("smoothing", "gravity"), default: 100 },
        { id: "output_method", group: "Output", label: "Output", type: "choice", options: ["ncurses", "noncurses", "raw", "sdl", "sdl_glsl"], at: ini("output", "method"), default: "ncurses" },
        { id: "channels", group: "Output", label: "Channels", type: "choice", options: ["stereo", "mono"], optionLabels: ["Stereo", "Mono"], at: ini("output", "channels"), default: "stereo" },
        { id: "orientation", group: "Output", label: "Grows from", type: "choice", options: ["bottom", "top", "left", "right", "horizontal"], optionLabels: ["Bottom", "Top", "Left", "Right", "Middle"], at: ini("output", "orientation"), default: "bottom" },
        { id: "input_method", group: "Input", label: "Audio from", type: "choice", options: ["pulse", "pipewire", "alsa", "fifo", "portaudio", "jack"], at: ini("input", "method"), default: "pulse" },
        { id: "source", group: "Input", label: "Source", help: "auto: the default output's monitor.", type: "text", at: ini("input", "source"), default: "auto" }
    ] },
    monitor: { name: "btop", file: "btop/btop.conf", note: "btop reads this when it starts, and writes it when you change settings inside it.", settings: [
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
    fetch: { name: "fastfetch", file: "fastfetch/config.jsonc", note: "Read every time fastfetch runs.", settings: [
        { id: "logo_type", group: "Logo", label: "Logo", type: "choice", options: ["auto", "builtin", "small", "file", "file-raw", "kitty", "sixel", "chafa", "none"], at: { kind: "jsonc", object: "logo", key: "type" }, default: "auto" },
        { id: "logo_source", group: "Logo", label: "From", help: "A logo's name, or a file for the file kinds.", type: "text", at: { kind: "jsonc", object: "logo", key: "source" } },
        { id: "logo_width", group: "Logo", label: "Width", type: "number", min: 1, max: 80, step: 1, unit: "chars", at: { kind: "jsonc", object: "logo", key: "width" } },
        { id: "logo_height", group: "Logo", label: "Height", type: "number", min: 1, max: 80, step: 1, unit: "lines", at: { kind: "jsonc", object: "logo", key: "height" } },
        { id: "display_color", group: "Text", label: "Key colour", help: "A colour name (cyan, magenta…) or an escape code.", type: "text", at: { kind: "jsonc", object: "display", key: "color" } }
    ] },
    prompt: { name: "Starship", file: "starship.toml", note: "Read by every new prompt.", settings: [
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
