.pragma library

// Guide's search: words, not letters in a row, so a question finds its answer. Each word counts
// for how rare it is and where it stands (the title most), by its stem ("bouncing" finds
// "bounces"), its start while you're still typing it, or with a letter wrong.
//   const ix = build(entries); find(ix, "how do i stop windows bouncing", 40)

const STOP = new Set(("a an and any are as at be by can could do does dont for from get have how i im in into is isnt it its like make me my "
    + "no not of off on or please should so that the their them then there these this to turn up use want was way what when where which who why "
    + "will with without would you your").split(" "))
const FIELDS = [["title", 3], ["words", 1.6], ["text", 1], ["sub", 0.5]]

// what people call things here, by stem: the word they type → the one that's written
const ALSO = { bigger: "siz", larger: "siz", smaller: "siz", background: "wallpaper", hotkey: "shortcut", keybind: "shortcut", transparent: "opacity",
               font: "text", quick: "speed", fast: "speed", reboot: "restart" }

function stem(w) {
    let s = w.replace("colour", "color").replace("grey", "gray")
    for (const end of ["ing", "ed", "es", "s"])
        if (s.length - end.length >= 3 && s.endsWith(end) && !s.endsWith("ss")) { s = s.slice(0, -end.length); break }
    if (s.length > 3 && s[s.length - 1] === s[s.length - 2] && "aeiousl".indexOf(s[s.length - 1]) < 0) s = s.slice(0, -1)
    return s.length > 3 && s.endsWith("e") ? s.slice(0, -1) : s
}
// "Wi-Fi's colour" → wi, fi, wifi, colour
function words(text) {
    const out = []
    for (const run of String(text || "").toLowerCase().replace(/[’']s\b/g, "").replace(/[’']/g, "").split(/[^a-z0-9-]+/)) {
        const parts = run.split("-").filter(p => p)
        out.push(...parts)
        if (parts.length > 1) out.push(parts.join(""))
    }
    return out
}

function build(entries) {
    const at = new Map()            // stem → { entry: how much it counts there }
    entries.forEach((e, i) => {
        for (const [field, much] of FIELDS) for (const w of words(e[field])) {
            const s = stem(w)
            let m = at.get(s)
            if (!m) at.set(s, m = new Map())
            if ((m.get(i) || 0) < much) m.set(i, much)
        }
    })
    return { entries: entries, at: at }
}

// one letter wrong, missing, extra or swapped
function near(a, b) {
    if (Math.abs(a.length - b.length) > 1) return false
    let i = 0
    while (i < a.length && i < b.length && a[i] === b[i]) i++
    if (a.length === b.length) return a.slice(i + 1) === b.slice(i + 1) || (a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2))
    return a.length > b.length ? a.slice(i + 1) === b.slice(i) : a.slice(i) === b.slice(i + 1)
}

function find(ix, query, most) {
    const typed = words(query)
    if (!typed.length) return []
    const kept = typed.filter(w => !STOP.has(w)), use = kept.length ? kept : typed
    const n = ix.entries.length, score = new Map(), hit = new Map()
    use.forEach((w, k) => {
        const q = stem(w), other = ALSO[w] || ALSO[q], best = new Map(), last = k === use.length - 1
        for (const [s, places] of ix.at) {
            const like = s === q ? 1 : s.startsWith(w) || (q.length >= 3 && s.startsWith(q)) ? (last ? 0.8 : 0.6) : s === other ? 0.7 : q.length >= 4 && near(s, q) ? 0.45 : 0
            if (!like) continue
            const rare = Math.log(1 + n / places.size)
            for (const [e, much] of places) { const v = like * rare * much; if (v > (best.get(e) || 0)) best.set(e, v) }
        }
        for (const [e, v] of best) { score.set(e, (score.get(e) || 0) + v); hit.set(e, (hit.get(e) || 0) + 1) }
    })
    const whole = query.trim().toLowerCase(), out = []
    for (const [e, v] of score) {
        const it = ix.entries[e], title = it.title.toLowerCase()
        const all = Math.pow(hit.get(e) / use.length, 1.5)
        out.push({ e: it, i: e, s: v * all * (it.weight || 1) * (title === whole ? 2 : title.startsWith(whole) ? 1.4 : 1) })
    }
    out.sort((a, b) => b.s - a.s || a.i - b.i)
    return out.slice(0, most || 40).map(r => r.e)
}
