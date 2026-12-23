.pragma library
// What the Wallpaper Maker draws: a recipe is a plain object of settings (and its five colours),
// so it can be kept, gone back to and drawn again at any size.

// [sky's top, horizon, furthest hill, nearest hill, the light], and where the light looks best
const PALETTES = [
    { id: "blue-hour", name: "Blue hour", colours: ["#1c2c54", "#96b0dc", "#5c7aaa", "#0e182c", "#eef0fa"] },
    { id: "ember", name: "Ember", colours: ["#5e2848", "#faaa6e", "#ce6854", "#301222", "#ffe2aa"] },
    { id: "moss", name: "Moss", colours: ["#96c4be", "#e8f0ce", "#86b282", "#143428", "#fffce2"] },
    { id: "lilac", name: "Lilac", colours: ["#483678", "#e6b4d6", "#9e7aba", "#261844", "#ffe8ee"] },
    { id: "sand", name: "Sand", colours: ["#eccca0", "#fae8cc", "#deb07c", "#784a2c", "#fffaec"] },
    { id: "slate", name: "Slate", colours: ["#3c4650", "#aab4ba", "#74808a", "#161c22", "#f2f4f6"] },
    { id: "teal", name: "Teal", colours: ["#083846", "#78c8c4", "#32828c", "#041e28", "#e2faf0"] },
    { id: "rose", name: "Rose", colours: ["#fabec4", "#ffe8e0", "#e88c9c", "#6e2442", "#fffaf4"] },
    { id: "midnight", name: "Midnight", colours: ["#05070f", "#27365e", "#1c2947", "#03050b", "#f4efe0"] },
    { id: "aurora", name: "Aurora", colours: ["#07131f", "#3f9c86", "#1f5a5c", "#030c12", "#e6fff4"] }
]
const COLOURS = ["skyTop", "horizon", "farHill", "nearHill", "light"]

const DEFAULTS = {
    palette: "blue-hour", skyTop: "#1c2c54", horizon: "#96b0dc", farHill: "#5c7aaa", nearHill: "#0e182c", light: "#eef0fa",
    seed: 1, kind: "rolling", hills: 6, level: 46, rough: 7, detail: 50,
    disc: "sun", x: 72, y: 24, discSize: 8, glow: 35, stars: 0, mist: 15, grain: 0,
    size: "screen"
}
const RANGES = { seed: [1, 9999], hills: [1, 12], level: [20, 85], rough: [0, 20], detail: [0, 100], x: [0, 100], y: [0, 100],
    discSize: [1, 30], glow: [0, 100], stars: [0, 100], mist: [0, 100], grain: [0, 100] }
const KINDS = ["rolling", "peaks", "dunes"]
const DISCS = ["none", "sun", "moon"]
const SIZES = { "1080p": [1920, 1080], "1440p": [2560, 1440], "4k": [3840, 2160], ultrawide: [3440, 1440], phone: [1440, 3120] }

function hex(v) { return typeof v === "string" && /^#?[0-9a-f]{6}$/i.test(v.trim()) ? "#" + v.trim().replace("#", "").toLowerCase() : "" }

// anything (a file someone edited, an older version's) as a whole recipe that can be drawn
function clean(o) {
    const r = {}
    o = o && typeof o === "object" ? o : {}
    for (const k in DEFAULTS) {
        const d = DEFAULTS[k], v = o[k]
        if (RANGES[k]) r[k] = typeof v === "number" && isFinite(v) ? Math.round(Math.max(RANGES[k][0], Math.min(RANGES[k][1], v))) : d
        else if (COLOURS.indexOf(k) >= 0) r[k] = hex(v) || d
        else r[k] = typeof v === "string" ? v : d
    }
    if (KINDS.indexOf(r.kind) < 0) r.kind = DEFAULTS.kind
    if (DISCS.indexOf(r.disc) < 0) r.disc = DEFAULTS.disc
    if (r.size !== "screen" && !SIZES[r.size]) r.size = "screen"
    if (["custom", "theme"].indexOf(r.palette) < 0 && !PALETTES.some(p => p.id === r.palette)) r.palette = "custom"
    return r
}

function put(recipe, id, colours) {
    const r = Object.assign({}, recipe, { palette: id })
    COLOURS.forEach((k, i) => r[k] = colours[i])
    return r
}
function withPalette(recipe, id) {
    const p = PALETTES.find(p => p.id === id)
    return p ? put(recipe, id, p.colours) : recipe
}

// ── colours ── [h 0..360, s 0..1, l 0..1] as "#rrggbb"
function hsl(h, s, l) {
    const f = n => {
        const k = (n + (((h % 360) + 360) % 360) / 30) % 12, a = s * Math.min(l, 1 - l)
        return Math.round(255 * (l - a * Math.max(-1, Math.min(k - 3, Math.min(9 - k, 1))))).toString(16).padStart(2, "0")
    }
    return "#" + f(0) + f(8) + f(4)
}

// five colours that go together, round one hue: a bright day or a night, the horizon a step warmer
// or cooler than the sky, the hills between the horizon and the dark
function mixed(rnd) {
    const h = rnd() * 360, turn = (rnd() < 0.5 ? -1 : 1) * (12 + rnd() * 48), day = rnd() < 0.35
    const s = 0.3 + rnd() * 0.35
    return day
        ? [hsl(h, s, 0.72), hsl(h + turn, s, 0.9), hsl(h + turn * 0.6, s * 0.8, 0.64), hsl(h + turn * 0.3, s, 0.2), hsl(h + turn, 0.8, 0.96)]
        : [hsl(h, s + 0.1, 0.16 + rnd() * 0.12), hsl(h + turn, s + 0.1, 0.66 + rnd() * 0.1), hsl(h + turn * 0.6, s, 0.44), hsl(h, s, 0.09), hsl(h + turn, 0.8, 0.93)]
}

// other hills under the same sky
function newHills(recipe, rnd) { return Object.assign({}, recipe, { seed: 1 + Math.floor(rnd() * 9999) }) }

// other colours on the same hills
function newColours(recipe, rnd) { return put(recipe, "custom", mixed(rnd)) }

// everything but the picture's size
function surprise(recipe, rnd) {
    const between = (a, b) => Math.round(a + rnd() * (b - a)), one = l => l[Math.floor(rnd() * l.length)]
    let r = rnd() < 0.6 ? withPalette(recipe, one(PALETTES).id) : newColours(recipe, rnd)
    const dark = luma(r.skyTop) < 0.16
    r = Object.assign(r, {
        seed: between(1, 9999), kind: one(["rolling", "rolling", "peaks", "dunes"]), hills: between(4, 9), level: between(38, 58), detail: between(20, 80),
        disc: dark ? one(["sun", "moon", "moon", "none"]) : one(["sun", "sun", "sun", "none"]),
        x: between(18, 82), y: between(14, 34), discSize: between(4, 11), glow: between(20, 55),
        stars: dark && rnd() < 0.7 ? between(20, 60) : 0, mist: between(0, 55), grain: rnd() < 0.2 ? between(20, 50) : 0
    })
    r.rough = r.kind === "peaks" ? between(5, 10) : between(4, 9)
    return clean(r)
}
function luma(c) { return parseInt(c.slice(1, 3), 16) / 255 * 0.3 + parseInt(c.slice(3, 5), 16) / 255 * 0.59 + parseInt(c.slice(5, 7), 16) / 255 * 0.11 }

function sizeOf(recipe, screen) { return recipe.size === "screen" ? screen : SIZES[recipe.size] }
// "blue-hour-peaks", the saved picture's name
function nameOf(recipe) { return recipe.palette + "-" + (recipe.kind === "rolling" ? "hills" : recipe.kind) }
