// every word, field and icon the shells and apps draw is shared/'s SmoothText, SmoothInput or SymbolIcon: one look,
// smooth at any size. (The few that can't be say why.)
const assert = require("assert"), fs = require("fs"), path = require("path")
const root = path.join(__dirname, "../..")
const may = {
    "shared/SmoothText.qml": "it is the one", "shared/SmoothInput.qml": "it is the one", "shared/SymbolIcon.qml": "it is the one",
    "shared/emoji/shell.qml": "colour emoji are pictures",
    "quickshell/primitive/SearchBar.qml": "its field is never seen: it only takes the typing",
    "puffy/LockScreen.qml": "its field is never seen: it only takes the typing",
    "quickshell/controlcenter/DevicePill.qml": "SymbolIcon, told whether it draws an icon or a letter"
}
const plain = /(?<![\w.])(Text|TextInput|TextEdit|Label)\s*\{|\bIcon\s*\{|:\s*(Text|TextInput|TextEdit)\s*\{|Material Symbols|\.fillText\(|(NativeRendering|CurveRendering)/
const bad = []
let files = 0
const walk = at => fs.readdirSync(at, { withFileTypes: true }).forEach(f => {
    const p = path.join(at, f.name), rel = path.relative(root, p)
    if (f.isDirectory() && f.name !== "target") walk(p)
    if (!f.isFile() || !f.name.endsWith(".qml") || rel in may) return     // (links are read where they live)
    files++
    fs.readFileSync(p, "utf8").split("\n").forEach((l, i) => { if (plain.test(l.replace(/\/\/.*/, ""))) bad.push(rel + ":" + (i + 1) + ": " + l.trim()) })
})
for (const d of ["droplet", "quickshell", "puffy", "shared"]) walk(path.join(root, d))
assert(files > 100, "only " + files + " files read")
assert.deepStrictEqual(bad, [], "use SmoothText, SmoothInput or SymbolIcon")
console.log("smooth text: ok (" + files + " files)")
