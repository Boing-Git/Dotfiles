.pragma library
.import "settings/schema.js" as S
.import "settings/keycapture.js" as K

// What the pages show, out of the index (`omniformis guide index`). Settings are named and grouped
// by the Settings app's own schema.js, so both say the same.

// every setting of every place: { at (its place), place (that place's name), group, label, help,
// link (what opens Settings on it), fine (one of Dial-E's Advanced ones) }
function settings(index) {
    const s = index.settings, out = []
    const nameOf = {}
    for (const p of index.places) nameOf[p.id] = p.label
    const add = (at, items, fine) => {
        for (const i of items) out.push({ at: at, place: nameOf[at], group: i.group, label: i.label, help: i.help || "", fine: !!fine,
            // many Advanced ones share a name: the group finds the one
            link: at + "/settings/" + i.label + (fine ? " " + i.group : "") })
    }
    const puffy = S.puffyItems(s.puffy)
    for (const p of index.places) {
        if (p.app) add(p.id, S.APPS[p.app].settings)
        else if (p.id === "hyprland") add(p.id, S.hyprItems(s.hyprland))
        else if (p.id === "widgets") add(p.id, puffy.filter(i => i.widget))
        else if (p.id === "puffy") add(p.id, puffy.filter(i => !i.widget && !i.common))
        else if (p.id === "dial-e") {
            add(p.id, s.dial)
            add(p.id, s.advanced.map(a => ({ group: "Advanced · " + a.label + " · " + a.section, label: S.advancedLabel(a.type, a.key), help: S.advancedHelp(a) })), true)
        } else if (s[p.id]) add(p.id, p.id === "shells" ? s[p.id].concat(puffy.filter(i => i.common)) : s[p.id])
    }
    return out
}

// a shortcut's keys as chips, written the way Settings → Shortcuts writes them ("Off": it has none)
function chips(bind) {
    if (!bind || !bind.resolved.length) return ["Off"]
    const parts = bind.resolved[0].split(" + ")
    if (bind.combo.indexOf("{n}") >= 0) parts[parts.length - 1] = "1–9"
    return parts.map(k => K.label(K.canonicalModifier(k) || k))
}

function shellNames(index, ids) {
    return ids.map(id => { const s = index.shells.find(x => x.id === id); return s ? s.name : id })
}
// "Dial-E and Droplet", or "every shell"
function where(index, ids) {
    if (!ids.length || ids.length === index.shells.length) return "every shell"
    return shellNames(index, ids).join(" and ")
}

// a doc's words without the Markdown, for searching and for a line of it
function plain(md) {
    return md.replace(/```[\s\S]*?```/g, " ").replace(/!?\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/<[^>]+>/g, " ")
        .replace(/^\s*\|?[\s|:-]+\|?\s*$/gm, " ").replace(/[`*|#>]/g, " ").replace(/\s+/g, " ").trim()
}

// the M3E shape a feature's icon is on, where it has no picture: always the same one
const LOOKS = ["12SidedCookie", "Sunny", "4SidedCookie", "Pentagon", "9SidedCookie", "Gem", "8LeafClover", "Clamshell"]
function shapeOf(id) { return LOOKS[Array.from(id).reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 9973, 0) % LOOKS.length] }

// ── one list of everything, for the search ──
//   { kind, title, sub (what it is), text (its words), icon, keys, go (what opening it does), weight }
function entries(index, all) {
    const out = [], byKey = {}
    for (const k of index.keys) byKey[k.key] = k
    for (const f of index.features)
        out.push({ kind: "feature", title: f.name, sub: "Feature  ·  " + sentence(where(index, f.shells)), text: f.say, words: f.words || "", icon: f.icon,
                   keys: (f.keys || []).filter(k => byKey[k] && byKey[k].active).map(k => chips(byKey[k]).join(" + ")), go: { feature: f.id }, weight: 1.25 })
    for (const a of index.apps)
        out.push({ kind: "app", title: a.name, sub: "App  ·  " + a.kind, text: a.say, words: a.words, icon: "apps", go: { run: a.command }, weight: 1.15 })
    for (const s of index.shells)
        out.push({ kind: "shell", title: s.name, sub: "Shell", text: s.say, icon: s.icon, go: { page: "shells", tab: s.id }, weight: 1.1 })
    for (const p of index.places)
        out.push({ kind: "place", title: p.label, sub: "Settings  ·  " + p.group, text: "", words: p.tabs.map(t => t.label).join(" "), icon: p.icon, go: { settings: p.id }, weight: 1.05 })
    for (const k of index.keys)
        out.push({ kind: "key", title: k.description, sub: "Shortcut  ·  " + k.category, text: chips(k).join(" "), icon: "keyboard", keys: [chips(k).join(" + ")],
                   go: { settings: "shortcuts/settings/" + k.description }, weight: k.active ? 1 : 0.6 })
    for (const s of all)
        out.push({ kind: "setting", title: s.label, sub: "Setting  ·  " + s.place + "  ·  " + s.group, text: s.help, words: s.place + " " + s.group, icon: "tune",
                   go: { settings: s.link }, weight: s.fine ? 0.55 : 1 })
    out.push({ kind: "video", title: "Make a video of the shells", sub: "Guide", text: "A video of the shells being used, cut to music.", words: "movie film record trailer showcase tour",
               icon: "movie", go: { over: "video" }, weight: 1 })
    out.push({ kind: "differences", title: "Not in every shell", sub: "Guide", text: "What some of the shells can do and the others can't.", words: "missing only difference compare lacks parity",
               icon: "compare", go: { page: "shells", tab: "some" }, weight: 1 })
    for (const c of index.commands)
        out.push({ kind: "command", title: c.usage, sub: "Command", text: sentence(plain(c.say)), icon: "terminal", go: { page: "hood", tab: "commands" }, weight: 0.7 })
    for (const f of index.folders)
        out.push({ kind: "folder", title: f.name + "/", sub: "Folder", text: sentence(plain(f.say)), icon: "folder", go: { page: "hood", tab: "folders" }, weight: 0.7 })
    index.docs.forEach((d, i) =>
        out.push({ kind: "doc", title: d.title, sub: "Read  ·  " + d.doc, text: plain(d.text), icon: "article", go: { doc: i }, weight: 0.6 }))
    return out
}
function sentence(s) { return s.charAt(0).toUpperCase() + s.slice(1) }

// what the local AI is told of an entry
function fact(e) {
    const keys = e.keys && e.keys.length ? " Keys: " + e.keys.join(" or ") + "." : ""
    return { title: e.sub.replace(/\s+·\s+/g, ", ") + ": " + e.title, text: e.kind === "key" ? keys.trim() : e.text + keys }
}
