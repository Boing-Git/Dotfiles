.pragma library

// The desktop icons' places (Widgets/DesktopIcons.qml): cells [column, row] of a grid filled down, then across.

const key = c => c[0] + "," + c[1]

// a cell for each of `names`: the one it was put in (`places`, by name) if that is on the screen and nobody
// before it has it, else the first free one. Whatever has no room at all is left out. `full`: cells
// something else is over (a widget), as { "column,row": true }
function arrange(names, places, cols, rows, full) {
    const out = {}, taken = Object.assign({}, full)
    const put = (n, c) => { out[n] = c; taken[key(c)] = true }
    for (const n of names) {
        const c = places[n]
        if (c && c[0] >= 0 && c[0] < cols && c[1] >= 0 && c[1] < rows && !taken[key(c)]) put(n, c)
    }
    for (const n of names) {
        if (out[n]) continue
        const c = nearest([0, 0], out, cols, rows, full)
        if (c) put(n, c)
    }
    return out
}

// the free cell nearest to `to` (down before across), null when there is none; `cells`: what arrange gave
function nearest(to, cells, cols, rows, full) {
    const taken = Object.assign({}, full)
    for (const n in cells) taken[key(cells[n])] = true
    let best = null, least = Infinity
    for (let c = 0; c < cols; c++) for (let r = 0; r < rows; r++) {
        // (a hair more for across, so a tie goes down)
        const far = (c - to[0]) * (c - to[0]) * (to[0] || to[1] ? 1.01 : 1e6) + (r - to[1]) * (r - to[1])
        if (far < least && !taken[key([c, r])]) { least = far; best = [c, r] }
    }
    return best
}

// the cells (w x h, the first `edge` in from the corner) that `rects` reach into
function covered(rects, edge, w, h, cols, rows) {
    const out = {}
    for (const r of rects)
        for (let c = Math.max(0, Math.floor((r.x - edge) / w)); c < cols && edge + c * w < r.x + r.width; c++)
            for (let y = Math.max(0, Math.floor((r.y - edge) / h)); y < rows && edge + y * h < r.y + r.height; y++) out[key([c, y])] = true
    return out
}

// ── an open folder ── where its `n` things go, w x h each: { spots: [{ x, y }], width, height }
function rows(n, w, h, columns) {
    const out = []
    for (let i = 0; i < n; i++) out.push({ x: (i % columns) * w, y: Math.floor(i / columns) * h })
    return { spots: out, width: Math.min(n, columns) * w, height: Math.ceil(n / columns) * h }
}
// round a middle that stays free for the folder's name: one ring for up to nine, then rings of 7, 14 and 21
const RING_MOST = 42
function rings(n, w, h) {
    const first = w * 1.25, out = [], turns = []
    if (n <= 9) turns.push({ r: Math.max(first, n * w * 1.02 / (2 * Math.PI)), n: n })
    else for (let r = first, left = n; left > 0; r += h) {
        const fit = Math.min(left, Math.floor(2 * Math.PI * r / w))
        turns.push({ r: r, n: fit })
        left -= fit
    }
    const half = turns[turns.length - 1].r + 62
    for (const t of turns) for (let i = 0; i < t.n; i++) {
        // (one goes under the name, two on either side of it)
        const a = (i / t.n + (t.n === 1 ? 0.5 : t.n === 2 ? 0.75 : 0)) * 2 * Math.PI
        out.push({ x: half + t.r * Math.sin(a) - w / 2, y: half - t.r * Math.cos(a) - h / 2 })
    }
    return { spots: out, width: 2 * half, height: 2 * half }
}
// the one the arrow key goes to from `from`: the nearest that way, straight ahead before aside
function step(spots, from, dx, dy) {
    if (from < 0 || from >= spots.length) return 0
    let best = from, least = Infinity
    spots.forEach((s, i) => {
        const x = s.x - spots[from].x, y = s.y - spots[from].y, ahead = x * dx + y * dy, aside = Math.abs(x * dy) + Math.abs(y * dx)
        if (ahead > 1 && ahead + 2 * aside < least) { least = ahead + 2 * aside; best = i }
    })
    return best
}

// what a file is: "picture", or the Material symbol for it
function kind(name) {
    const e = (/\.([^.]+)$/.exec(name) || ["", ""])[1].toLowerCase()
    if (/^(png|jpe?g|gif|bmp|svg)$/.test(e)) return "picture"
    if (/^(mp4|mkv|webm|mov|avi)$/.test(e)) return "movie"
    if (/^(mp3|flac|ogg|opus|wav|m4a)$/.test(e)) return "music_note"
    if (/^(zip|7z|rar|tar|gz|xz|zst|bz2)$/.test(e)) return "folder_zip"
    if (e === "pdf") return "picture_as_pdf"
    return "draft"
}

// a .desktop file's own name and icon
function entry(text) {
    const part = (/\[Desktop Entry\]([^]*?)(\n\[|$)/.exec(text) || ["", ""])[1]
    const get = k => (new RegExp("^" + k + "\\s*=\\s*(.*)$", "m").exec(part) || ["", ""])[1].trim()
    return { name: get("Name"), icon: get("Icon") }
}

// a name nobody in `names` has: "Folder", "Folder 2", ...
function fresh(name, names) {
    let out = name
    for (let i = 2; names.indexOf(out) >= 0; i++) out = name + " " + i
    return out
}

function url(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }

// a name a file can have ("" if it can't)
function clean(name) {
    const n = name.trim()
    return n === "" || n[0] === "." || n.indexOf("/") >= 0 ? "" : n
}
