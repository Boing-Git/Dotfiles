.pragma library

// Which item is meant by what was typed. `items` is the bar's list ({ name, words }); the answer is an
// index into it, or -1. The closest kind of match wins (the whole name, its start, the start of
// one of its words, the start of a word it's also known by, then anywhere in either), and between
// two alike the one that comes first in the list: apps by how much you use them, then the rest.
// Several words may each match their own way ("dark mode", "sound out"). Tested by
// scripts/tests/spotlight-search.test.js
function plain(s) {
    // (Wi‑Fi is wifi, Café is cafe)
    return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[\u2010-\u2015'’.-]/g, "").replace(/\s+/g, " ").trim()
}
function rank(item, q) {
    const name = plain(item.name), words = plain(item.words)
    if (name === q) return 0
    if (name.startsWith(q)) return 1
    if (name.split(" ").some(w => w.startsWith(q))) return 2
    if (words.split(" ").some(w => w === q)) return 3
    if (words.split(" ").some(w => w.startsWith(q))) return 4
    if (name.includes(q)) return 5
    const parts = q.split(" "), all = (name + " " + words).split(" ")
    if (parts.length > 1 && parts.every(p => all.some(w => w.startsWith(p)))) return 6
    // (inside a word of the others it's known by: only once enough was typed to mean it)
    return q.length > 2 && words.includes(q) ? 7 : 99
}
function best(items, text) {
    const q = plain(text)
    if (q === "") return -1
    let at = -1, least = 99
    for (let i = 0; i < items.length && least > 0; i++) {
        const r = rank(items[i], q)
        if (r < least) { least = r; at = i }
    }
    return at
}
// the rest of the name, to show after what was typed ("fire" → "fox"); "" when it doesn't start with it
function rest(name, text) {
    const n = String(name || "")
    return text !== "" && n.toLowerCase().startsWith(text.toLowerCase()) ? n.slice(text.length) : ""
}
