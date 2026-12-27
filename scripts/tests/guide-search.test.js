#!/usr/bin/env node
// Checks Guide's search (shared/guide/search.js) over what it really searches: this repo's facts
// (`omniformis guide index`), named by facts.js. A question in your own words finds its answer.
//   node scripts/tests/guide-search.test.js
const fs = require("fs"), os = require("os"), path = require("path"), vm = require("vm"), assert = require("assert")
const { execFileSync } = require("child_process")
const root = path.resolve(__dirname, "../..")

function load(file, imports) {
    const src = fs.readFileSync(path.join(root, file), "utf8").replace(/^\s*\.(pragma|import).*$/gm, "")
    const names = [...src.matchAll(/^(?:const|function|let|var)\s+([A-Za-z0-9_]+)/gm)].map(m => m[1])
    const ctx = Object.assign({ Qt: {} }, imports)
    vm.runInNewContext(src + "\n;globalThis.__lib = {" + names.join(",") + "}", ctx)
    return ctx.__lib
}
const S = load("shared/settings/schema.js"), K = load("shared/settings/keycapture.js")
const Facts = load("shared/guide/facts.js", { S, K }), Search = load("shared/guide/search.js")

const cache = fs.mkdtempSync(path.join(os.tmpdir(), "guide-"))
process.on("exit", () => fs.rmSync(cache, { recursive: true }))
const file = execFileSync("python3", [path.join(root, "scripts/dotfiles"), "guide", "index"], { env: Object.assign({}, process.env, { XDG_CACHE_HOME: cache }) }).toString().trim()
const index = JSON.parse(fs.readFileSync(file)), all = Facts.settings(index)
const ix = Search.build(Facts.entries(index, all))
let n = 0
const test = (name, fn) => { fn(); n++; console.log("ok -", name) }

// one of the first `within` results is called `title`
function finds(question, title, within) {
    const got = Search.find(ix, question, within).map(e => e.title)
    assert.ok(got.includes(title), "“" + question + "” should find " + title + ", not " + got.join(" | "))
}

test("questions find their answers", () => {
    finds("how do I make windows not bounce", "Reduce motion", 3)
    finds("how do i stop windows bouncing", "Reduce motion", 3)
    finds("take a screenshot of an area", "Screenshot tool", 3)
    finds("change the wallpaper", "Wallpaper dial", 5)
    finds("where is the screen AI?", "Free Hand (screen AI)", 3)
    finds("what does low-spec mode do", "Low-spec mode", 2)
    finds("make the text bigger", "Font size", 6)
    finds("my laptop is slow", "Low-spec mode", 3)
    finds("turn off the computer", "Power dial", 4)
})
test("a word being typed, or typed wrong", () => {
    finds("wallpa", "Wallpaper dial", 5)
    finds("wallpaer", "Wallpaper effects", 6)
    finds("reduce mo", "Reduce motion", 2)
    finds("wifi", "Control center", 5)
    finds("lock", "Lock screen", 4)
})
test("nothing found is nothing, and nothing asked too", () => {
    assert.strictEqual(Search.find(ix, "zzyzzx", 9).length, 0)
    assert.strictEqual(Search.find(ix, "  ", 9).length, 0)
    assert.strictEqual(Search.find(ix, "?!", 9).length, 0)
})
test("every setting has a place, a name, a group and a way to it", () => {
    assert.ok(all.length > 400, String(all.length))
    for (const s of all) {
        assert.ok(s.place && s.label && s.group, JSON.stringify(s))
        assert.ok(s.link.startsWith(s.at + "/settings/" + s.label), s.link)
    }
})
test("every entry opens something and says what it is", () => {
    for (const e of ix.entries) assert.ok(e.title && e.sub && e.icon && e.go && Object.keys(e.go).length && Facts.fact(e).title, JSON.stringify(e))
})
test("a search is quick enough to run as you type", () => {
    const from = Date.now()
    for (let i = 0; i < 20; i++) Search.find(ix, "how do i change the wallpaper on dial-e", 40)
    assert.ok(Date.now() - from < 1000, (Date.now() - from) / 20 + " ms each")
})
console.log(n + " tests passed")
