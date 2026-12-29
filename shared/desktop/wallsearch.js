.pragma library
// Finds wallpapers by what is typed (edit mode's Wallpaper panel, EditPanel.qml): part of a name, what is in it
// ("city"), a colour ("blue", "teal", "#3050ff"), or several of them ("city blue"). `seen` is what
// `omniformis wallpaper-colors` found: { path: { color, palette: [["#rrggbb", share], …] } }.
// Node tests it: scripts/tests/wallsearch.test.js

// a picture is of a kind when its name has one of these words
const KINDS = {
    anime:    ["anime", "girl", "manga", "waifu", "sidonia", "ghibli", "naruto", "kimi"],
    city:     ["city", "street", "town", "urban", "building", "tokyo", "neon", "skyline", "rooftop", "balcony"],
    nature:   ["nature", "forest", "forrest", "tree", "mountain", "garden", "flower", "lake", "river", "field", "leaf", "butterfl"],
    space:    ["space", "star", "planet", "galaxy", "comet", "moon", "nebula", "cosmos", "astronaut"],
    sky:      ["sky", "sunset", "sunrise", "cloud", "dawn", "dusk"],
    night:    ["night", "dark", "midnight"],
    game:     ["game", "arcade", "pixel", "retro", "minecraft", "zelda"],
    room:     ["room", "classroom", "lofi", "desk", "window", "cafe", "bedroom", "library"],
    ocean:    ["ocean", "sea", "beach", "wave", "water", "island"],
    abstract: ["abstract", "minimal", "geometric", "pattern", "gradient", "shape"],
    vehicle:  ["car", "train", "bike", "plane", "ship", "boat"]
}
// colours by name, on top of the hues below
const NAMED = {
    black: "#000000", white: "#ffffff", silver: "#c0c0c0", charcoal: "#36454f", slate: "#708090",
    brown: "#7b4a2a", chocolate: "#5c3317", tan: "#d2b48c", beige: "#e8dcc0", cream: "#fffdd0",
    sand: "#c2b280", khaki: "#c3b091", olive: "#808000", maroon: "#800000", wine: "#722f37",
    crimson: "#dc143c", scarlet: "#ff2400", ruby: "#9b111e", cherry: "#d2042d", rose: "#e8457a",
    coral: "#ff7f50", salmon: "#fa8072", peach: "#ffcba4", apricot: "#fbceb1", rust: "#b7410e",
    copper: "#b87333", bronze: "#cd7f32", amber: "#ffbf00", gold: "#d4af37", mustard: "#e1ad01",
    lemon: "#fff44f", lime: "#32cd32", chartreuse: "#7fff00", mint: "#98ff98", sage: "#9caf88",
    emerald: "#50c878", jade: "#00a86b", forest: "#228b22", moss: "#8a9a5b", teal: "#008080",
    turquoise: "#40e0d0", aqua: "#00ffff", cerulean: "#007ba7", azure: "#007fff", sky: "#87ceeb",
    cobalt: "#0047ab", sapphire: "#0f52ba", royal: "#4169e1", navy: "#000080", midnight: "#191970",
    indigo: "#4b0082", violet: "#8f00ff", lavender: "#b57edc", lilac: "#c8a2c8", plum: "#8e4585",
    magenta: "#ff00ff", fuchsia: "#c154c1", orchid: "#da70d6", mauve: "#b784a7", blush: "#de5d83",
    neon: "#39ff14", pastel: "#c9b6e4", ice: "#d6f1ff", snow: "#fffafa", ash: "#b2beb5"
}

function rgb(hex) { const n = parseInt(hex.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255] }

// what a colour is called: its hue, and dark, light or grey
function hues(hex) {
    if (!hex) return []
    const [r, g, b] = rgb(hex).map(v => v / 255), mx = Math.max(r, g, b), d = mx - Math.min(r, g, b), l = mx - d / 2
    const out = l < 0.2 ? ["dark"] : l > 0.8 ? ["light"] : []
    if (d < 0.06 || d / mx < 0.18) return out.concat(["grey", "gray"])
    const h = ((mx === r ? (g - b) / d : mx === g ? (b - r) / d + 2 : (r - g) / d + 4) * 60 + 360) % 360
    return out.concat(h < 15 ? "red" : h < 40 ? "orange" : h < 65 ? "yellow" : h < 165 ? "green" : h < 195 ? "cyan"
        : h < 255 ? "blue" : h < 290 ? "purple" : h < 345 ? "pink" : "red")
}

// CIE Lab: there, equal distances look equally different to the eye (in RGB light blue and peach are "close")
function lab(hex) {
    const [r, g, b] = rgb(hex).map(v => { v /= 255; return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) })
    const f = t => t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116
    const x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047), y = f(0.2126 * r + 0.7152 * g + 0.0722 * b)
    return [116 * y - 16, 500 * (x - y), 200 * (y - f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883))]
}
// how near a picture comes to a colour (0 the same, past NEAR another colour): the closest part of it that isn't a
// speck, a big one a little closer. A darker one of a colour is still that colour, so lightness counts for half
const NEAR = 22
function away(found, hex) {
    const [l, a, b] = lab(hex)
    return Math.min(Infinity, ...((found && found.palette) || []).filter(p => p[1] >= 0.08).map(([c, share]) => {
        const [l2, a2, b2] = lab(c)
        return Math.hypot((l - l2) * 0.5, a - a2, b - b2) - 6 * share
    }))
}

// (a word typed can be one of JavaScript's own, "constructor")
function own(list, word) { return Object.prototype.hasOwnProperty.call(list, word) ? list[word] : undefined }

// the paths that match every word, best first: by name, then by what is in it, then by how near the colour is
function search(paths, seen, typed) {
    const words = typed.trim().toLowerCase().split(/\s+/).filter(w => w !== "")
    if (words.length === 0) return paths
    const rate = path => {
        const name = path.split("/").pop().toLowerCase(), found = own(seen, path)
        let sum = name.startsWith(words[0]) ? -1 : 0
        for (const w of words) {
            if (name.includes(w)) continue
            const hex = /^#[0-9a-f]{6}$/.test(w) ? w : /^#[0-9a-f]{3}$/.test(w) ? "#" + w.slice(1).replace(/./g, "$&$&") : own(NAMED, w)
            const far = hex ? away(found, hex) : Infinity
            if ((own(KINDS, w) || []).some(k => name.includes(k)) || (found && hues(found.color).includes(w))) sum += 1
            else if (far < NEAR) sum += 2 + far / 100
            else return Infinity
        }
        return sum
    }
    return paths.map((p, i) => [rate(p), i, p]).filter(r => r[0] < Infinity).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(r => r[2])
}
