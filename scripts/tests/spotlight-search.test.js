// Spotlight's search (spotlight/search.js): which item a few letters mean.
// Run: node scripts/tests/spotlight-search.test.js
const assert = require("assert"), fs = require("fs"), path = require("path"), vm = require("vm")
const box = {}
vm.createContext(box)
vm.runInContext(fs.readFileSync(path.join(__dirname, "../../spotlight/search.js"), "utf8").replace(/^\.pragma library/m, ""), box)

const items = [
    { name: "Firefox", words: "web browser internet" }, { name: "Files", words: "folders nautilus" }, { name: "Café Notes", words: "" },
    { name: "Volume", words: "sound loud audio speaker mute" }, { name: "Wi\u2011Fi", words: "internet network wireless wlan" },
    { name: "Sound output", words: "sound out audio device speakers headphones hdmi" }, { name: "Bluetooth", words: "pair devices" }, { name: "Dark mode", words: "theme night light colours" },
    { name: "Do not disturb", words: "focus dnd quiet silence" }, { name: "Power", words: "shut down restart reboot log out" },
    { name: "Game mode", words: "performance fps gaming" }, { name: "Power Statistics", words: "battery" }, { name: "Blue hills", words: "wallpaper" },
]
const find = q => { const i = box.best(items, q); return i < 0 ? null : items[i].name }
for (const [q, name] of [
    ["f", "Firefox"], ["fil", "Files"], ["cafe", "Café Notes"], ["wifi", "Wi\u2011Fi"], ["wi-fi", "Wi\u2011Fi"], ["WIFI", "Wi\u2011Fi"], ["lou", "Volume"],
    ["mute", "Volume"], ["sound", "Sound output"], ["dnd", "Do not disturb"], ["dark", "Dark mode"], ["mode", "Dark mode"], ["game", "Game mode"],
    ["power", "Power"], ["power s", "Power Statistics"], ["restart", "Power"], ["log out", "Power"], ["hills", "Blue hills"], ["blue", "Bluetooth"], ["blue h", "Blue hills"], ["fox", "Firefox"], ["  vol ", "Volume"],
]) assert.strictEqual(find(q), name, q)
// nothing by that name, or nothing typed
for (const q of ["zzq", "", "   ", "-"]) assert.strictEqual(find(q), null, JSON.stringify(q))
// two letters inside a word are no match; the first of two alike wins
assert.strictEqual(find("oa"), null)
assert.strictEqual(box.best([{ name: "A one", words: "" }, { name: "A two", words: "" }], "a"), 0)
// the rest of the name, after what was typed
assert.strictEqual(box.rest("Firefox", "fire"), "fox")
assert.strictEqual(box.rest("Firefox", "FIRE"), "fox")
assert.strictEqual(box.rest("Volume", "lou"), "")
assert.strictEqual(box.rest("Volume", ""), "")
// QML looks an id up before a function or a property of the same name: `toggle()` beside `id: toggle` calls the item
const dir = path.join(__dirname, "../../spotlight")
for (const f of fs.readdirSync(dir).filter(f => f.endsWith(".qml") && !fs.lstatSync(path.join(dir, f)).isSymbolicLink())) {
    const text = fs.readFileSync(path.join(dir, f), "utf8").replace(/\/\/.*$/gm, "")
    const ids = new Set([...text.matchAll(/\bid: (\w+)/g)].map(m => m[1]))
    const named = [...text.matchAll(/\bfunction (\w+)\(|\bproperty [\w<>.]+ (\w+)/g)].map(m => m[1] || m[2])
    // (called bare: `win.level()` and `property var item` read through its owner are fine)
    for (const n of named) if (ids.has(n)) assert.ok(!new RegExp(`(?<![.\\w])${n}\\(`).test(text.replace(new RegExp(`function ${n}\\(`, "g"), "")), f + ": id and function " + n)
}
console.log("spotlight search ok")
