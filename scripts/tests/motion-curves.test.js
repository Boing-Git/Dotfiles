#!/usr/bin/env node
// Checks shared/settings/curves.js (the Motion editor's maths): Hyprland's bezier and spring,
// styles, the Lua it writes, and that the shells' files survive a read + write untouched.
//   node scripts/tests/motion-curves.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const root = path.resolve(__dirname, "../..")

// a `.pragma library` file as QML loads it: its top-level names become the library's
function load(file) {
    const src = fs.readFileSync(file, "utf8").replace(/^\.pragma library\s*$/m, "")
    const names = [...src.matchAll(/^(?:const|function|let|var)\s+([A-Za-z0-9_]+)/gm)].map(m => m[1])
    const ctx = {}
    vm.runInNewContext(src + "\n;globalThis.__lib = {" + names.join(",") + "}", ctx)
    return ctx.__lib
}
const C = load(path.join(root, "shared/settings/curves.js"))
const near = (a, b, eps, what) => assert.ok(Math.abs(a - b) <= eps, `${what}: ${a} is not within ${eps} of ${b}`)
let n = 0
const test = (name, fn) => { fn(); n++; console.log("ok -", name) }

test("a linear bezier is the identity", () => {
    const b = C.bake([0, 0, 1, 1])
    for (const x of [0.01, 0.1, 0.33, 0.5, 0.9, 0.99]) near(C.bezierY(b, x), x, 0.002, "y(" + x + ")")
    assert.strictEqual(C.bezierY(b, 0), 0); assert.strictEqual(C.bezierY(b, 1), 1)
})

test("a bezier reads like the exact curve (solved by bisection)", () => {
    const p = [0.05, 0.7, 0.1, 1], b = C.bake(p)
    for (const x of [0.02, 0.1, 0.25, 0.5, 0.8]) {
        let lo = 0, hi = 1
        for (let i = 0; i < 60; i++) { const t = (lo + hi) / 2; if (C.cubic(t, 0, p[0], p[2], 1) < x) lo = t; else hi = t }
        near(C.bezierY(b, x), C.cubic(lo, 0, p[1], p[3], 1), 0.01, "y(" + x + ")")
    }
})

test("an overshooting bezier reports its overshoot, a bezier lasts speed x 100 ms", () => {
    const r = C.run({ type: "bezier", p: [0.42, 1.67, 0.21, 0.9] }, 4.21)
    near(r.overshoot, 0.092, 0.005, "overshoot (M3's expressive fast peaks ~9% past)")
    near(r.duration, 0.421, 1e-9, "duration")
    assert.strictEqual(C.valueAt(r, 10), 1)
})

test("Hyprland's spring matches a fine numeric integration", () => {
    const sp = { mass: 1, stiffness: 238.1191, damping: 24.21279333 }   // Hyprland's default "easy"
    near(C.dampingRatio(sp), 0.7845, 0.001, "ratio")
    const s = { value: 0, velocity: 0 }
    C.springAdvance(s, sp, 0.25)
    let x = 0, v = 0
    for (let i = 0; i < 250000; i++) { const a = (sp.stiffness * (1 - x) - sp.damping * v) / sp.mass; v += a * 1e-6; x += v * 1e-6 }
    near(s.value, x, 1e-4, "value at 250 ms")
})

test("the three damping branches meet at critical damping", () => {
    const k = 300, at = ratio => { const s = { value: 0, velocity: 0 }; C.springAdvance(s, { mass: 1, stiffness: k, damping: C.dampingFor(ratio, k, 1) }, 0.1); return s.value }
    near(at(0.99999), at(1), 1e-3, "under vs critical")
    near(at(1.00001), at(1), 1e-3, "over vs critical")
})

test("what a panel holds comes in when the panel is first at its full size", () => {
    const M = load(path.join(root, "puffy/theme/motion.js"))
    for (const p of [[0.42, 1.67, 0.21, 0.9], [0.38, 1.21, 0.22, 1], [0.2, 0, 0, 1], [0, 0, 1, 1]]) {
        const at = M.lands(p), b = C.bake(p)
        near(C.bezierY(b, at), 0.99, 0.03, "there at " + at)
        assert.ok(at === 1 || C.bezierY(b, at * 0.9) < 0.985, "and not before")
    }
})

test("a spring ends where Hyprland stops it, and reports bounces", () => {
    const r = C.run({ type: "spring", mass: 1, stiffness: 100, damping: 4 }, 99)
    assert.ok(r.bounces >= 3 && r.overshoot > 0.3, JSON.stringify({ b: r.bounces, o: r.overshoot }))
    near(r.pts[r.pts.length - 1][1], 1, 0.0011, "end")
    const calm = C.run({ type: "spring", mass: 1, stiffness: 400, damping: 40 }, 1)
    assert.strictEqual(calm.bounces, 0); assert.ok(calm.overshoot < 0.001)
})

test("styles parse and print the way Hyprland takes them", () => {
    assert.strictEqual(JSON.stringify(C.parseStyle("popin 87%")), JSON.stringify({ base: "popin", side: "", percent: 87 }))
    assert.strictEqual(JSON.stringify(C.parseStyle("slide left")), JSON.stringify({ base: "slide", side: "left", percent: -1 }))
    assert.strictEqual(C.parseStyle("gnome").base, "gnomed")
    assert.strictEqual(C.formatStyle("window", "popin", "", 80), "popin 80%")
    assert.strictEqual(C.formatStyle("window", "slide", "top", -1), "slide top")
    assert.strictEqual(C.formatStyle("workspace", "slidefade", "", 30), "slidefade 30%")
    assert.strictEqual(C.formatStyle("workspace", "fade", "", 30), "fade")
    assert.ok(C.styleValid("windowsIn", "popin 50%") && C.styleValid("borderangle", "loop"))
    assert.ok(!C.styleValid("fadeIn", "slide") && !C.styleValid("layersIn", "gnomed"))
})

test("leaves inherit like the docs say, the angles start off", () => {
    const doc = { curves: {}, leaves: { windows: { enabled: true, speed: 4, curve: "linear", style: "slide" } }, options: {} }
    assert.strictEqual(C.effective(doc, "windowsIn").from, "windows")
    assert.strictEqual(C.effective(doc, "fadeIn").speed, 8)
    assert.strictEqual(C.effective(doc, "borderangle").enabled, false)
    assert.strictEqual(C.LEAVES.length, 34)
    for (const l of C.LEAVES) if (l.parent) assert.ok(C.LEAF[l.parent], l.name + "'s parent")
})

test("the Lua lists only own leaves; live sets every leaf", () => {
    const doc = { curves: { pop: { type: "spring", mass: 1, stiffness: 120, damping: 14 }, ease: { type: "bezier", p: [0.2, 0, 0, 1] } },
                  leaves: { global: { enabled: true, speed: 10, curve: "default", style: "" },
                            windowsIn: { enabled: true, speed: 4.1, curve: "pop", style: "popin 87%" },
                            fadeDim: { enabled: false, speed: 1, curve: "default", style: "" } },
                  options: { workspace_wraparound: true } }
    const file = C.lua(doc, false)
    assert.ok(file.includes('hl.curve("pop", { type = "spring", mass = 1, stiffness = 120, damping = 14 })'))
    assert.ok(file.includes('hl.curve("ease", { type = "bezier", points = { {0.2, 0}, {0, 1} } })'))
    assert.ok(file.includes('hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, spring = "pop", style = "popin 87%" })'))
    assert.ok(file.includes('hl.animation({ leaf = "fadeDim", enabled = false })'))
    assert.ok(file.includes("animations = { workspace_wraparound = true },"))
    assert.ok(!file.includes('leaf = "windowsOut"'))
    const live = C.lua(doc, true)
    for (const l of C.LEAVES) assert.ok(live.includes('leaf = "' + l.name + '"'), l.name)
    assert.ok(live.includes('leaf = "windowsOut", enabled = true, speed = 10, bezier = "default" })'), "inherits global")
    assert.strictEqual(JSON.stringify(C.problems(doc)), JSON.stringify([]))
})

test("problems catch what Hyprland would refuse", () => {
    const bad = { curves: { "1x": { type: "spring", mass: 0.5, stiffness: 100, damping: 10 }, b: { type: "bezier", p: [0, 2.5, 1, 1] } },
                  leaves: { fadeIn: { enabled: true, speed: 0, curve: "nope", style: "slide" } }, options: {} }
    const p = C.problems(bad).join("\n")
    for (const w of ["curve name", "mass must be above 0.5", "between -1 and 2", "no curve called", "speed must", "isn't one of its styles"])
        assert.ok(p.includes(w), "missing: " + w)
})

// ── the shells' motion.js: one format for all of them ──
const SHELL_FILES = { "dial-e": "quickshell/motion.js", puffy: "puffy/theme/motion.js", droplet: "droplet/motion.js", spotlight: "spotlight/motion.js" }

test("every shell's motion.js reads in the one format, with groups and help", () => {
    for (const shell in SHELL_FILES) {
        const r = C.readMotion(fs.readFileSync(path.join(root, SHELL_FILES[shell]), "utf8"))
        assert.ok(r, shell + " reads")
        const info = C.shellInfo(shell)
        assert.strictEqual(info.file, SHELL_FILES[shell])
        for (const id in info.originals) assert.ok(id in r.values, shell + ": " + id + " is in the file")
        for (const t of r.tokens) { assert.ok(t.group, shell + ": " + t.id + " has a group"); assert.ok(t.help, shell + ": " + t.id + " says what it moves") }
    }
    const d = C.readMotion(fs.readFileSync(path.join(root, "quickshell/motion.js"), "utf8"))
    assert.strictEqual(d.tokens.length, 13)
    assert.strictEqual(d.tokens.find(t => t.id === "shake").kind, "spring")
    const p = C.readMotion(fs.readFileSync(path.join(root, "puffy/theme/motion.js"), "utf8"))
    assert.strictEqual(p.tokens.find(t => t.id === "base").kind, "duration")
    assert.strictEqual(p.values.standard.length, 4)
})

test("a write keeps every line it didn't change byte for byte, and stays JavaScript", () => {
    for (const shell in SHELL_FILES) {
        const text = fs.readFileSync(path.join(root, SHELL_FILES[shell]), "utf8")
        const r = C.readMotion(text)
        assert.strictEqual(C.writeMotion(text, JSON.parse(JSON.stringify(r.values))), text, shell + " round trip")
        const v = JSON.parse(JSON.stringify(r.values)), t = r.tokens[0]
        v[t.id] = t.kind === "spring" ? { stiffness: 1234, dampingRatio: 0.42 } : t.kind === "curve" ? [0.1, 0.2, 0.3, 1.25] : 333
        const out = C.writeMotion(text, v)
        new vm.Script(out.replace(/^\s*\.pragma library\s*$/m, ""))
        assert.strictEqual(out.split("\n").filter((l, i) => l !== text.split("\n")[i]).length, 1, shell + ": one line changed")
        assert.strictEqual(JSON.stringify(C.readMotion(out).values[t.id]), JSON.stringify(v[t.id]))
    }
})

test("a file that isn't in the format is left alone", () => {
    assert.strictEqual(C.readMotion("const springs = {\n    a: { stiffness: 1 },\n};\n"), null)
    assert.strictEqual(C.writeMotion("const springs = {\n    a: 5,\n};\n", { a: 1 }), null)
    assert.strictEqual(C.readMotion("nothing here"), null)
})

test("names read as words, without their group's word", () => {
    assert.strictEqual(C.labelOf("lockSlide", "Lock"), "Slide")
    assert.strictEqual(C.labelOf("standardFastSpatial", "Standard"), "Fast spatial")
    assert.strictEqual(C.labelOf("travel", "Circles"), "Travel")
    assert.strictEqual(C.labelOf("shake", "Shake"), "Shake")
})

test("who reads a value comes out of a grep, per shell", () => {
    const d = C.usersFrom("quickshell/AudioOsd.qml:12:springs.standard.fast.spatial\nquickshell/x/ClockFace.qml:3:expressiveFastEffects\n"
        + "quickshell/x/ClockFace.qml:9:Prefs.fastSpatial\nquickshell/Hints.qml:1:shakeSpring\nnoise", "dial-e",
        ["standardFastSpatial", "expressiveFastEffects", "expressiveFastSpatial", "shake"])
    assert.strictEqual(JSON.stringify(d.standardFastSpatial), '["AudioOsd"]')
    assert.strictEqual(JSON.stringify(d.expressiveFastEffects), '["ClockFace"]')
    assert.strictEqual(JSON.stringify(d.expressiveFastSpatial), '["ClockFace"]')
    assert.strictEqual(JSON.stringify(d.shake), '["Hints"]')
    const p = C.usersFrom("puffy/windows/PowerMenu.qml:3:Vars.customExpressiveSpatialSlow\npuffy/a/B.qml:1:Vars.animationDuration", "puffy", ["expressiveSpatialSlow", "base"])
    assert.strictEqual(JSON.stringify(p), '{"expressiveSpatialSlow":["PowerMenu"],"base":["B"]}')
    assert.ok(/Vars\\.customStandard\|/.test(C.grepPattern("puffy", ["standard", "standardDecelerate"])))
})

test("the vertical variant turns only the workspaces' slides", () => {
    assert.strictEqual(C.verticalStyle("slide"), "slidevert")
    assert.strictEqual(C.verticalStyle("slidefade 20%"), "slidefadevert 20%")
    assert.strictEqual(C.verticalStyle("fade"), "fade")
    assert.strictEqual(C.verticalStyle("slidevert"), "slidevert")
    const doc = { curves: {}, leaves: { workspaces: { enabled: true, speed: 5, curve: "default", style: "slide" },
                                        windows: { enabled: true, speed: 5, curve: "default", style: "slide" } }, options: {} }
    const live = C.lua(doc, true, true)
    assert.ok(/leaf = "workspaces".*style = "slidevert"/.test(live))
    assert.ok(/leaf = "windows".*style = "slide"/.test(live))
    assert.ok(/leaf = "workspaces".*style = "slide"/.test(C.lua(doc, true, false)))
})

test("a spring becomes the QML curve the shells use (8 pieces, ends at 1)", () => {
    const c = C.springCurve({ stiffness: 1400, dampingRatio: 0.9 })
    assert.strictEqual(c.bezier.length, 48)
    assert.strictEqual(c.bezier[46], 1)
    assert.strictEqual(c.bezier[47], 1)
    near(c.duration, 213, 3, "fast spatial lasts")
})

// every QML and JS file of the shells, each once (not through the links between them)
const files = []
const walk = d => { for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    if (e.isDirectory() && e.name !== "target") walk(path.join(d, e.name))
    else if (e.isFile() && /\.(qml|js)$/.test(e.name)) files.push(path.join(d, e.name))
} }
for (const d of ["droplet", "quickshell", "puffy", "shared"]) walk(path.join(root, d))

test("a curve handed straight to Qt is six numbers long (it ignores any other)", () => {
    const greeter = load(path.join(root, "puffy/greeter/variables/variables.js"))
    for (const [k, v] of Object.entries(greeter)) if (/^(m3|custom)[A-Z]/.test(k) && Array.isArray(v)) assert.strictEqual(v.length % 6, 0, "greeter " + k)
    for (const f of files) for (const m of fs.readFileSync(f, "utf8").matchAll(/bezierCurve: \[([^\]]*)\]/g))
        assert.strictEqual(m[1].split(",").length % 6, 0, path.relative(root, f) + ": " + m[0])
})

test("whatever changes on a Behavior has a curve (or is a spring)", () => {
    for (const f of files) for (const m of fs.readFileSync(f, "utf8").matchAll(/Behavior on [\w.]+ \{[^{}]*\b(?:Number|Color)Animation \{([^{}]*)\}/g))
        assert.ok(m[1].includes("easing"), path.relative(root, f) + ": " + m[0].replace(/\s+/g, " "))
})

console.log(`\n${n} passed`)
