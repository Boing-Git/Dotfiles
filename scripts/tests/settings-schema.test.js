#!/usr/bin/env node
// Checks shared/settings/schema.js (what the Settings app's pages show): the apps' config files
// read and written in place (every other line untouched), and the sources' settings turned into
// the one shape the pages draw.
//   node scripts/tests/settings-schema.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const root = path.resolve(__dirname, "../..")

function load(file) {
    const src = fs.readFileSync(file, "utf8").replace(/^\s*\.pragma library\s*$/m, "")
    const names = [...src.matchAll(/^(?:const|function|let|var)\s+([A-Za-z0-9_]+)/gm)].map(m => m[1])
    const ctx = {}
    vm.runInNewContext(src + "\n;globalThis.__lib = {" + names.join(",") + "}", ctx)
    return ctx.__lib
}
const S = load(path.join(root, "shared/settings/schema.js"))
let n = 0
const test = (name, fn) => { fn(); n++; console.log("ok -", name) }
const lines = t => t.split("\n")
const changed = (a, b) => lines(b).filter((l, i) => l !== lines(a)[i]).length

test("every app's settings read out of its real file and write back in place", () => {
    for (const app in S.APPS) {
        const a = S.APPS[app], text = fs.readFileSync(path.join(root, a.file), "utf8")
        assert.strictEqual(S.appItems(app, text).length, a.settings.length)
        for (const s of a.settings) {
            const v = S.readSetting(text, s), there = !!S.locate(text, s.at)
            if (there) assert.strictEqual(S.writeSetting(text, s, v), text, app + "." + s.id + ": the same value changes nothing")
            const next = s.type === "bool" ? !v : s.type === "number" ? (+v || 0) + (+v >= s.max ? -s.step : s.step)
                : s.type === "choice" ? s.options.find(o => o !== v) : "a test value"
            const out = S.writeSetting(text, s, next)
            if (out === null) { assert.ok(!there, app + "." + s.id + ": one that's there can be written"); continue }
            assert.strictEqual(JSON.stringify(S.readSetting(out, s)), JSON.stringify(next), app + "." + s.id + " reads back")
            if (there) {
                assert.strictEqual(lines(out).length, lines(text).length, app + "." + s.id + ": no lines added")
                assert.strictEqual(changed(text, out), 1, app + "." + s.id + ": one line changed")
            }
        }
    }
})

test("a value not in its file yet goes where its kind of file takes it", () => {
    const ini = "[general]\nframerate = 60\n\n[smoothing]\n# monstercat = 1\n"
    const s = S.appSetting("visualizer", "monstercat")
    assert.strictEqual(S.readSetting(ini, s), false)
    const out = S.writeSetting(ini, s, true)
    assert.ok(/\[smoothing\]\nmonstercat = 1/.test(out), out)
    assert.strictEqual(S.readSetting(out, s), true)
    const toml = '"$schema" = \'x\'\npalette = "colors"\nformat = """\n$all\n"""\n[time]\ndisabled = true\n'
    const nl = S.appSetting("prompt", "add_newline")
    const t2 = S.writeSetting(toml, nl, false)
    assert.ok(/^"\$schema" = 'x'\nadd_newline = false\n/.test(t2), t2)
    // a [table]'s own key of the same name isn't the top-level one
    assert.strictEqual(S.readSetting('[character]\nadd_newline = false\n', nl), true)
})

test("Hyprland's settings: choices read out of the help, ranges, words for the names", () => {
    const items = S.hyprItems([
        { key: "MasterOrientation", category: "Layout", type: "string", value: "left", enums: [], help: 'Master: where the master area sits ("left", "right", "top")' },
        { key: "gaps_in", category: "Decoration", type: "number", value: 5, enums: [], help: "Set the gap size between windows (inner)" },
        { key: "Pager", category: "General", type: "string", value: "less", enums: [], help: "Set the pager" },
        { key: "vrr", category: "Misc", type: "number", value: 0, enums: [], help: "Set variable refresh rate" },
        { key: "AnimateStyle", category: "Animation Style", type: "string", value: "custom", enums: ["expressive", "custom"], help: "Select style" },
        { key: "Layout", category: "General", type: "string", value: "B", enums: [], help: 'Select layout for hyprland ("A", "B"). B: the second one' },
        { key: "LowSpec", category: "General", type: "string", value: "auto", enums: [], help: 'For old hardware ("auto", "on", "off")' },
        { key: "liquidGlassPreset", category: "Window design", type: "string", value: "apple", enums: ["apple"], help: "Which glass" },
        { key: "windowStyle", category: "Window design", type: "string", value: "solid", enums: ["solid", "translucent", "liquid"], help: "How windows look" }
    ])
    assert.strictEqual(items[0].id, "windowStyle", "the style comes before what depends on it")
    assert.strictEqual(JSON.stringify(items.find(i => i.id === "liquidGlassPreset").needsValue), '["liquid"]')
    const by = id => items.find(i => i.id === id)
    assert.strictEqual(JSON.stringify(by("MasterOrientation").options), '["left","right","top"]')
    assert.strictEqual(by("MasterOrientation").help, "Master: where the master area sits")
    assert.strictEqual(by("gaps_in").max, 50)
    assert.strictEqual(by("gaps_in").unit, "px")
    assert.strictEqual(by("Pager").help, "", "help that only repeats the name goes")
    assert.strictEqual(by("vrr").type, "choice")
    assert.strictEqual(by("AnimateStyle").group, "Animation style")
    assert.strictEqual(by("Layout").help, "B: the second one", "the generic \"Select … for hyprland\" goes")
    assert.strictEqual(by("LowSpec").help, "For old hardware", "a named choice's list leaves its help too")
})

test("Puffy's settings: its own titles, choices and ranges; state and internals left out", () => {
    const items = S.puffyItems({ clockShape: "Sunny", panelOpacity: 0.6, mascots: true, _translucent: true, currentBrightness: 1, m3Standard: [0.2, 0, 0, 1], fontFamily: "X" })
    const ids = items.map(i => i.id)
    assert.ok(ids.indexOf("_translucent") < 0 && ids.indexOf("currentBrightness") < 0 && ids.indexOf("m3Standard") < 0)
    const shape = items.find(i => i.id === "clockShape")
    assert.strictEqual(shape.type, "choice")
    assert.strictEqual(shape.label, "Outline shape")   // under the Clock heading
    assert.strictEqual(items.find(i => i.id === "panelOpacity").max, 1)
    assert.strictEqual(items.find(i => i.id === "fontFamily").type, "text")
    // its page has only what is Puffy's, by name; the widgets' opacity is theirs
    const own = S.puffyItems({ wallpaperMaskShape: "Bun", clockDateShape: "Puffy", mediaPlayerExpandOverlaps: true, overviewScale: 1, widgetOpacity: 0.6 })
    assert.strictEqual(own.map(i => i.group + (i.widget ? " (widgets)" : "")).join(), "Wallpaper mask,Clock pill,Control centre,Overview,Every widget (widgets)")
    assert.strictEqual(own.filter(i => i.common).map(i => i.id).join(), "overviewScale", "the overview is every shell's: on the All shells page")
})

test("a settings file of Dial-E's Advanced: its section, a shape from a menu, back to its default", () => {
    const did = []
    const A = { schema: { Shot: [{ key: "edgeWidth", kind: "number", int: true, section: "Box", help: "h" }, { key: "gemShape", kind: "text", section: "Tools", help: "" }] },
                valueOf: (t, k) => ({ edgeWidth: 4, gemShape: "" })[k], defaultOf: (t, k) => ({ edgeWidth: 3, gemShape: "" })[k], rangeOf: () => [0, 10, 1],
                set: (t, k, v) => { did.push([t, k, v].join()); return "" }, reset: (t, k) => { did.push("reset " + t + "," + k); return "" } }
    const items = S.advancedItems(A, { type: "Shot" }, "Screenshot", ["Bun"])
    assert.strictEqual(items.map(i => i.id + " " + i.group + " " + i.type).join("; "), "advanced/Shot/edgeWidth Screenshot · Box number; advanced/Shot/gemShape Screenshot · Tools choice")
    assert.strictEqual(items[0].max, 10)
    assert.strictEqual(items[1].optionLabels.join(), "Default,Bun")
    S.setAdvanced(A, "advanced/Shot/edgeWidth", 5); S.setAdvanced(A, "advanced/Shot/edgeWidth", 3)
    assert.strictEqual(did.join("; "), "Shot,edgeWidth,5; reset Shot,edgeWidth")
})

test("the desktop widgets: a group each, its switch first, its name not repeated; nothing lost", () => {
    const vars = { mediaPlayerShape: "Puffy", desktopClockAnchorPoint: "Center", desktopIconsEnabled: true, desktopClockEnabled: true, mediaPlayerExpandOverlaps: false,
                   gameMode: false, panelOpacity: 0.6, desktopCalenderEnabled: false }
    const items = S.puffyItems(vars)
    assert.strictEqual(JSON.stringify(items.map(i => i.id).sort()), JSON.stringify(Object.keys(vars).filter(k => k !== "gameMode").sort()))   // Hyprland's Game mode sets it
    assert.strictEqual(JSON.stringify(items.filter(i => i.widget).map(i => i.group + ": " + i.label)),
        JSON.stringify(["Desktop icons: Show the desktop icons", "Clock: Show the clock", "Clock: Part that sits on it", "Calendar: Show the calendar", "Media player: Shape"]))
    const folder = S.puffyItems({ desktopIconsEnabled: true, desktopFolderStyle: "Full Screen" })[1]
    assert.strictEqual([folder.group, folder.label, folder.needs, folder.optionLabels.join()].join("|"), "Desktop icons|Open folder|desktopIconsEnabled|Card,Circle,Cookie,Row,Full screen")
    const water = S.puffyItems({ desktopWaterGoal: 8, desktopWaterEnabled: true })
    assert.strictEqual(water.map(i => i.group + ": " + i.label).join(), "Water: Show the water,Water: Glasses a day")
    assert.strictEqual(water[1].max, 16)
    assert.strictEqual(items.find(i => i.id === "mediaPlayerExpandOverlaps").widget, false)   // the control center's own
})

test("Dial-E's settings keep its own types, ranges and defaults", () => {
    const items = S.dialItems([
        { key: "glide", group: "Feel", label: "Glide", type: "number", value: 8, default: 8, help: "h", min: 0, max: 10 },
        { key: "inactiveScale", group: "Design", label: "Unpicked size", type: "number", value: 0.85, default: 0.8, min: 0.5, max: 1 },
        { key: "shapeStyle", group: "Design", label: "Shapes", type: "choice", value: "round", default: "expressive", options: ["expressive", "round"] }
    ])
    assert.strictEqual(items[0].step, 1)
    assert.strictEqual(items[1].step, 0.01)
    assert.strictEqual(JSON.stringify(items[2].optionLabels), '["Expressive","Round"]')
    assert.strictEqual(items[2].default, "expressive")
})

test("the modifiers stand in their order, whatever is between them", () => {
    const keys = ["MM", "blur_size", "QM", "SM", "gaps_in", "TM"].map(key => ({ key, category: "Modifiers", type: "text", value: "" }))
    assert.strictEqual(S.hyprItems(keys).map(i => i.id).filter(k => /^.M$/.test(k)).join(), "MM,SM,TM,QM")
})

test("only what does something now shows, under what it hangs on; the fine ones behind one More row; nothing lost", () => {
    const items = S.hyprItems([
        { key: "blur_size", category: "Blur", type: "number", value: 4 }, { key: "blur_enabled", category: "Blur", type: "bool", value: false },
        { key: "blur_passes", category: "Blur", type: "number", value: 4 }, { key: "blur_vibrancy", category: "Blur", type: "number", value: 0.2 },
        { key: "MasterSize", category: "Layout", type: "number", value: 0.5 }, { key: "ScrollingDirection", category: "Layout", type: "text", value: "right" },
        { key: "Layout", category: "General", type: "choice", enums: ["Scrolling", "Master"], value: "Master" }, { key: "MM", category: "Modifiers", type: "text", value: "SUPER" }, { key: "SM", category: "Modifiers", type: "text", value: "SHIFT" }
    ])
    const by = {}
    for (const i of items) by[i.id] = i
    const shelves = S.shelves(items), plain = v => JSON.parse(JSON.stringify(v))
    assert.deepStrictEqual(plain(shelves.Blur), { front: ["blur_enabled", "blur_size"], back: ["blur_passes", "blur_vibrancy"] })
    assert.deepStrictEqual(plain(shelves.Layout.front), ["Layout", "MasterSize", "ScrollingDirection"])
    assert.deepStrictEqual(plain(shelves.Layout.front).filter(id => S.applies(by[id], by)), plain(["Layout", "MasterSize"]))
    assert.strictEqual(S.moreRow("Blur", shelves.Blur, by).empty, true)                       // blur is off: nothing in there does anything
    by.blur_enabled.value = true; by.blur_passes.default = 3
    assert.strictEqual(S.moreRow("Blur", shelves.Blur, by).label, "More  ·  1 changed")
    assert.strictEqual(S.moreRow("Modifiers", shelves.Modifiers, by).label, "2 settings")   // nothing in front of them
    const all = Object.keys(shelves).reduce((out, g) => out.concat(shelves[g].front, shelves[g].back), [])
    assert.deepStrictEqual(Array.from(all, String).sort(), items.map(i => String(i.id)).sort())
})

test("a choice you can see has a drawing for every option, on its screen; one that can't be drawn keeps its words", () => {
    const P = load(path.join(root, "shared/settings/pictures.js"))
    const vars = [...fs.readFileSync(path.join(root, "puffy/theme/variables.js"), "utf8").matchAll(/^var (\w+) = (".*"|true|false|-?[\d.]+);$/gm)].map(m => [m[1], JSON.parse(m[2])])
    const items = S.puffyItems(vars), by = id => items.find(i => i.id === id)
    for (const id in P.KINDS) if (by(id)) assert.ok(P.has(by(id)), id + " has them all")
    for (const id of ["mediaPlayerShape", "desktopClockAnchorPoint"]) assert.ok(P.has(by(id)), id)
    assert.ok(!P.has(by("clockPillMode")))
    assert.ok(!P.has({ id: "puffy|pillPosition", type: "choice", options: ["Top", "Somewhere"] }))
    const shapes = load(path.join(root, "shared/m3shapes.js")).paths
    for (const o of by("mediaPlayerShape").options) assert.ok(shapes[P.draw("shape", o).shape], o + " is one of the shapes")
    // Spotlight's bar stays on its little screen however far from the edge it rests
    for (const edge of ["top", "bottom", "left", "right"]) for (const far of [0.04, 0.16, 0.5]) for (const b of P.draw("bar", edge, far).parts)
        assert.ok(b.x >= 0 && b.x + b.w <= 64 && b.y >= 0 && b.y + b.h <= 40, edge + " " + far)
    assert.strictEqual(P.iconOf("Widgets  ·  Clock"), "schedule")
})

console.log(`\n${n} passed`)
