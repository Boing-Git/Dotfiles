.pragma library

// What a choice looks like, for the Settings app's picture tiles (Pictures.qml): the small drawing of one option of
// a setting, on a screen of 64 × 40.
//   { screen, parts: [{ x, y, w, h, r, c, o, dx, dy }], shape, icon }
//     screen  drawn on a little screen
//     parts   rounded boxes: their place and corners, `c` a colour role, `o` how solid, `line`: with an edge (a colour that may be the tile's own); `dx`, `dy`: where it slides in
//             from when you point at it
//     shape   one of the M3 shapes (m3shapes.js), or icon: a Material symbol
// A setting has pictures when every one of its options has one (kindOf, has); the others keep their words.

const KINDS = {
    pillPosition: "edge", mediaPlayerOrientation: "player", mediaPlayerLyricsExpansion: "lyrics", panelStyle: "panel", controlCenterGrid: "grid",
    desktopIconsPlacement: "icons", desktopFolderStyle: "folder", desktopFolderOpening: "opening", clockSecondHandStyle: "second",
    desktopAudioVisualizerLayout: "music", desktopAudioVisualizerLineArrangement: "music", desktopAudioVisualizerLineDirection: "way",
    desktopAudioVisualizerColorMode: "colours", wallpaperMaskColor: "role", clockDateBadgeColor: "role", desktopAudioVisualizerColor: "role",
    desktopAudioVisualizerGradientStart: "role", desktopAudioVisualizerGradientEnd: "role", ringColors: "role", circleColors: "role",
    circleShape: "circles", shellStyle: "glass", widgetStyle: "glass", windowStyle: "glass", shell: "shell",
    Layout: "tiling", MasterOrientation: "master", ScrollingDirection: "way", gesture_direction: "way", orientation: "bars", trackStyle: "track"
}
function kindOf(it) {
    if (!it || it.type !== "choice") return ""
    const id = String(it.id).split("|").pop()
    return it.pic || KINDS[id] || (/AnchorPoint$/.test(id) ? "anchor" : /Shape$/.test(id) ? "shape" : "")
}
function has(it) {
    const kind = kindOf(it)
    return kind !== "" && it.options.length > 0 && it.options.every(o => !!draw(kind, o))
}

const p = (x, y, w, h, r, c, o, dx, dy) => ({ x: x, y: y, w: w, h: h, r: r, c: c || "primary", o: o === undefined ? 1 : o, dx: dx || 0, dy: dy || 0 })
const on = parts => ({ screen: true, parts: parts })
const off = parts => ({ screen: false, parts: parts })
const soft = "outline"
// a line of `n` dots or bars along f(0 .. 1) → [x, y, w, h, r]
const run = (n, f, c) => Array.from({ length: n }, (_, i) => { const b = f(i / (n - 1), i); return p(b[0], b[1], b[2], b[3], b[4], c) })
const ring = (n, cx, cy, far, size, c) => Array.from({ length: n }, (_, i) => p(cx + far * Math.cos(i / n * 2 * Math.PI) - size / 2, cy + far * Math.sin(i / n * 2 * Math.PI) - size / 2, size, size, size / 2, c))
const HEARD = [5, 9, 16, 24, 14, 20, 11, 6]
const ROLES = { three: ["primary", "secondary", "tertiary"], kind: ["secondary_container", "tertiary_container"], transparent: [] }

// a bar of `long` × `thick` at an edge of the screen, `gap` in from it
function at(edge, long, thick, gap, c) {
    const up = edge === "left" || edge === "right", w = up ? thick : long, h = up ? long : thick
    const x = edge === "left" ? gap : edge === "right" ? 64 - gap - w : 32 - w / 2, y = edge === "top" ? gap : edge === "bottom" ? 40 - gap - h : 20 - h / 2
    return p(x, y, w, h, Math.min(w, h) / 2, c, 1, edge === "left" ? -gap - w - 2 : edge === "right" ? gap + w + 2 : 0, edge === "top" ? -gap - h - 2 : edge === "bottom" ? gap + h + 2 : 0)
}

// `look`: a number of the same page that shows in it (how far Spotlight rests from its edge, 0 to 0.5)
function draw(kind, value, look) {
    const v = String(value).toLowerCase()
    switch (kind) {
    case "shape": return value === "" ? { icon: "auto_awesome" } : { shape: String(value) }
    case "circles": return { shape: v === "circle" ? "Circle" : "Flower" }
    case "edge": return ["top", "bottom", "left", "right"].indexOf(v) < 0 ? null : on([at(v, 22, 5, 3)])
    case "drop": {
        const e = at(v, 18, 18, -9, "primary"), s = v === "left" || v === "right" ? [0, 13] : [13, 0], i = at(v, 7, 7, 13, "secondary")
        return on([e, i, Object.assign({}, i, { x: i.x + s[0], y: i.y + s[1] }), Object.assign({}, i, { x: i.x - s[0], y: i.y - s[1] })])
    }
    case "bar": {   // Spotlight's three pieces: it lies across, whichever edge it's near
        const up = v === "left" || v === "right", gap = Math.max(1, Math.min(up ? 26 : 16, (look === undefined ? 0.16 : look) * 40))
        const x = v === "left" ? gap : v === "right" ? 28 - gap : 14, y = v === "top" ? gap : v === "bottom" ? 32 - gap : 16
        const dx = v === "left" ? -x - 38 : v === "right" ? 64 - x + 2 : 0, dy = v === "top" ? -y - 10 : v === "bottom" ? 42 - y : 0
        return on([p(x, y, 20, 8, 3, soft, 1, dx, dy), p(x + 21, y, 7, 8, 1.5, "primary", 1, dx, dy), p(x + 29, y, 7, 8, 3, "tertiary", 1, dx, dy)])
    }
    case "anchor": {
        const x = /left/.test(v) ? 14 : /right/.test(v) ? 50 : 32, y = /top/.test(v) ? 8 : /bottom/.test(v) ? 32 : 20
        return off([p(14, 8, 36, 24, 5, soft, 0.45), p(x - 5, y - 5, 10, 10, 5, "primary")])
    }
    case "player": return v === "horizontal"
        ? off([p(6, 10, 52, 20, 6, soft, 0.35), p(10, 13, 14, 14, 7), p(29, 14, 18, 3, 1.5, "on_surface"), p(29, 22, 25, 3, 1.5)])
        : off([p(18, 0, 28, 40, 6, soft, 0.35), p(24, 4, 16, 16, 8), p(23, 24, 14, 3, 1.5, "on_surface"), p(23, 32, 18, 3, 1.5)])
    case "lyrics": return v === "horizontal"
        ? off([p(0, 11, 64, 18, 5, soft, 0.35), p(4, 14, 12, 12, 6), p(34, 14, 16, 2, 1, "on_surface", 0.4, -10), p(34, 19, 24, 3, 1.5, "primary", 1, -10), p(34, 25, 18, 2, 1, "on_surface", 0.4, -10)])
        : off([p(14, 0, 36, 40, 5, soft, 0.35), p(18, 3, 11, 11, 5.5), p(24, 19, 16, 2, 1, "on_surface", 0.4, 0, -8), p(20, 25, 24, 3, 1.5, "primary", 1, 0, -8), p(23, 32, 18, 2, 1, "on_surface", 0.4, 0, -8)])
    case "panel": return v === "floating" ? on([p(20, 4, 24, 7, 3.5)]) : v === "attached" ? on([p(20, -4, 24, 11, 4)])
        : v === "framed" ? on([p(0, 0, 64, 7, 0), p(0, 0, 3, 40, 0), p(61, 0, 3, 40, 0), p(0, 37, 64, 3, 0)]) : null
    case "grid": {
        const m = /^(\d+)x(\d+)$/.exec(v)
        if (!m) return null
        const c = +m[1], r = +m[2], w = (48 - (c - 1) * 2) / c, h = (36 - (r - 1) * 2) / r
        return off(Array.from({ length: c * r }, (_, i) => p(8 + i % c * (w + 2), 2 + Math.floor(i / c) * (h + 2), w, h, 2, i ? soft : "primary", i ? 0.6 : 1)))
    }
    case "icons": return on((v === "grid" ? [[8, 6], [21, 6], [34, 6], [8, 22], [21, 22]] : [[7, 5], [25, 11], [48, 6], [13, 25], [41, 23]]).map((a, i) => p(a[0], a[1], 9, 9, 3, i ? "secondary" : "primary")))
    case "folder": {
        const apps = ring(6, 32, 20, 11, 6, "primary")
        return v === "card" ? on([p(14, 5, 36, 30, 6, soft, 0.5)].concat([0, 1, 2, 3, 4, 5].map(i => p(18 + i % 3 * 10.5, 10 + Math.floor(i / 3) * 12, 7, 7, 2.5))))
            : v === "circle" ? on([p(14, 2, 36, 36, 18, soft, 0.5)].concat(apps))
            : v === "cookie" ? on(ring(9, 32, 20, 13, 11, "outline_variant").concat(p(19, 7, 26, 26, 13, "outline_variant"), apps))
            : v === "row" ? on([p(6, 13, 52, 14, 7, soft, 0.5)].concat([0, 1, 2, 3, 4].map(i => p(10 + i * 9.5, 17, 6, 6, 2))))
            : v === "full screen" ? on([p(0, 0, 64, 40, 0, soft, 0.5)].concat([0, 1, 2, 3, 4, 5, 6, 7].map(i => p(11 + i % 4 * 12, 9 + Math.floor(i / 4) * 14, 7, 7, 2.5)))) : null
    }
    case "opening": { const i = { grow: "open_in_full", bloom: "filter_vintage", spin: "rotate_right", fade: "gradient" }[v]; return i ? { icon: i } : null }
    case "way": {
        const i = { "left to right": "arrow_forward", "right to left": "arrow_back", "top to bottom": "arrow_downward", "bottom to top": "arrow_upward", right: "arrow_forward", left: "arrow_back",
                    down: "arrow_downward", up: "arrow_upward", vertical: "swap_vert", horizontal: "swap_horiz", both: "open_with", all: "zoom_out_map", none: "block" }[v]
        return i ? { icon: i } : null
    }
    case "second": {
        const face = [p(14, 2, 36, 36, 18, soft, 0.45), p(31, 9, 2.5, 12, 1.2, "on_surface"), p(31, 19, 10, 2.5, 1.2, "on_surface")]
        return off(face.concat(v === "orbiting dot" ? [p(20, 26, 6, 6, 3)] : v === "traditional line" ? [p(31.5, 20, 1.5, 15, 0.7)] : []))
    }
    case "music": {
        if (v === "linear") return off(run(8, (t, i) => [6 + i * 6.8, 34 - HEARD[i], 4.5, HEARD[i], 2.2]))
        if (v === "circular" || v === "shape") return off(ring(14, 32, 20, 15, v === "shape" ? 3 : 4.5))
        if (v === "grid") return off([].concat(...[0, 1, 2, 3, 4].map(r => run(7, t => { const k = Math.cos((r - 2) * 0.5); return [31 + (t - 0.5) * 34 * k, 6 + r * 6.5, 3, 3, 1.5] }))))
        if (v === "sand") return off([p(14, 2, 36, 36, 8, soft, 0.35)].concat(ring(12, 32, 20, 13, 2), ring(7, 32, 20, 6.5, 2)))
        if (v === "lines" || v === "row") return off(run(26, t => [4 + t * 53, 18 + Math.sin(t * 12) * 11 * Math.sin(t * Math.PI), 3, 3, 1.5]))
        return null
    }
    case "bars": return v === "horizontal" ? off(run(8, (t, i) => [6 + i * 6.8, 20 - HEARD[i] / 2, 4.5, HEARD[i], 2]))
        : v === "bottom" || v === "top" ? on(run(8, (t, i) => [6 + i * 6.8, v === "top" ? 0 : 40 - HEARD[i], 4.5, HEARD[i], 1]))
        : v === "left" || v === "right" ? on(run(6, (t, i) => [v === "left" ? 0 : 64 - HEARD[i], 3 + i * 6, HEARD[i], 4, 1])) : null
    case "colours": return off((v === "theme" ? ["primary", "secondary", "tertiary"] : v === "gradient" ? ["primary", "tertiary"] : ["primary"]).map((c, i, a) => p(32 - a.length * 8 + i * 16 - 1, 11, 18, 18, 9, c)))
    case "role": {
        const roles = ROLES[v] || [v === "surface" ? "surface_container_highest" : v]
        return roles.length ? off(roles.map((c, i, a) => p(32 - (a.length - 1) * 7 - 12 + i * 14, 8, 24, 24, 12, c)).map(d => Object.assign(d, { line: true }))) : { icon: "format_color_reset" }
    }
    case "glass": {
        const behind = [p(6, 4, 22, 22, 11, "tertiary"), p(38, 16, 20, 20, 10, "primary")]
        return v === "solid" ? on(behind.concat(p(13, 9, 38, 22, 6, "surface_container_highest")))
            : v === "translucent" ? on(behind.concat(p(13, 9, 38, 22, 6, "surface_container_highest", 0.72)))
            : v === "liquid" ? on(behind.concat(p(13, 9, 38, 22, 6, "on_surface", 0.55), p(14, 10, 36, 20, 5, "surface_container_highest", 0.62))) : null
    }
    case "shell": return v === "dial-e" ? on([p(16, 4, 32, 32, 16, "primary_container"), p(23, 11, 18, 18, 9, "surface_container"), p(30, 5, 4, 7, 2)])
        : v === "puffy" ? on([p(22, 3, 20, 5, 2.5), p(17, 11, 30, 25, 5, "primary_container"), p(20, 14, 11, 6, 3), p(33, 14, 11, 6, 3, soft)])
        : v === "droplet" ? draw("drop", "right") : v === "spotlight" ? draw("bar", "top") : null
    case "tiling": return v === "dwindle" ? on([p(2, 2, 29, 36, 3), p(33, 2, 29, 17, 3, soft), p(33, 21, 13.5, 17, 3, soft), p(48.5, 21, 13.5, 17, 3, soft)])
        : v === "master" ? on([p(2, 2, 36, 36, 3), p(40, 2, 22, 10.7, 3, soft), p(40, 14.7, 22, 10.7, 3, soft), p(40, 27.3, 22, 10.7, 3, soft)])
        : v === "scrolling" ? on([p(-12, 2, 20, 36, 3, soft), p(10, 2, 40, 36, 3), p(52, 2, 24, 36, 3, soft)])
        : v === "monocle" ? on([p(2, 2, 60, 36, 3)])
        : v === "infinite" ? on([p(-5, 5, 18, 13, 3, soft), p(17, 9, 26, 18, 3), p(47, 3, 26, 14, 3, soft), p(8, 31, 20, 16, 3, soft), p(48, 24, 12, 11, 3, soft)]) : null
    case "master": {
        const up = v === "top" || v === "bottom", a = v === "right" || v === "bottom"
        if (v === "center") return on([p(18, 2, 28, 36, 3), p(2, 2, 14, 36, 3, soft), p(48, 2, 14, 36, 3, soft)])
        return up ? on([p(2, a ? 17 : 2, 60, 21, 3), p(2, a ? 2 : 25, 29, 13, 3, soft), p(33, a ? 2 : 25, 29, 13, 3, soft)])
            : ["left", "right"].indexOf(v) >= 0 ? on([p(a ? 26 : 2, 2, 36, 36, 3), p(a ? 2 : 40, 2, 22, 17, 3, soft), p(a ? 2 : 40, 21, 22, 17, 3, soft)]) : null
    }
    case "track": return v === "straight" ? off([p(4, 18, 56, 4, 2)]) : off(run(28, t => [3 + t * 54, 18 + Math.sin(t * 19) * 4, 4, 4, 2]))
    }
    return null
}

// a group's own symbol, before its name ("Widgets  ·  Clock" in the search: Clock's)
const ICONS = {
    Shell: "swap_horiz", Style: "blur_on", "Every shell": "widgets", "Lock screen": "lock", Look: "palette", "Liquid glass": "water_drop", "Liquid glass of Dial-E and Puffy": "water_drop", Liquid: "water_drop",
    Sound: "volume_up", Equalizer: "equalizer", "OmniAction (Super + X)": "bolt", "Opening it": "open_in_new", "Try these": "lightbulb", "What it shows": "visibility",
    "Every widget": "widgets", "Desktop icons": "apps", Clock: "schedule", Calendar: "calendar_month", "Media player": "music_note", "Music visualizer": "graphic_eq", "System vitals": "monitor_heart",
    Weather: "partly_cloudy_day", "To-do list": "checklist", Water: "water_full", Batteries: "battery_full",
    Theme: "palette", Layout: "dashboard", "Clock pill": "schedule", "Wallpaper mask": "wallpaper", "Control centre": "tune", Overview: "grid_view", Scrolling: "swipe_vertical", General: "settings",
    Spotlight: "search", Droplet: "water_drop", Corners: "rounded_corner", Design: "design_services", Dials: "target", Extras: "extension", Feel: "touch_app", Hints: "lightbulb", Notify: "notifications",
    "Window design": "select_window", Decoration: "rounded_corner", "Animation style": "animation", Blur: "blur_on", Shadows: "ev_shadow", Input: "keyboard", Modifiers: "keyboard_command_key",
    "Navigation keys": "arrows_outward", Gestures: "swipe", Groupbar: "tab_group", "Environment variables": "terminal", Misc: "more_horiz",
    Text: "text_fields", Window: "select_window", Padding: "padding", Tabs: "tab", "This file": "description", Drawing: "brush", Smoothing: "airwave", Output: "output", Updates: "update", Keys: "keyboard",
    Processes: "list", CPU: "memory", "Memory and disks": "hard_drive", Logo: "image", Prompt: "terminal", Colours: "palette", Pages: "web_stories", Shortcuts: "keyboard", Computer: "computer"
}
function iconOf(group) {
    const parts = String(group).split("·").map(s => s.trim())
    return ICONS[parts[parts.length - 1]] || ICONS[parts[0]] || ""
}
