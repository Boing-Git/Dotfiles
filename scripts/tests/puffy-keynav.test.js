#!/usr/bin/env node
// Checks puffy/core/keynav.js (the arrows, Enter and Space in every Puffy panel) on a stand-in
// item tree: which control each arrow lands on, Enter / Space, and the list scroll.
//   node scripts/tests/puffy-keynav.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const root = path.resolve(__dirname, "../..")

// a `.pragma library` file as QML loads it, with the Qt names it reads
function load(file) {
    const src = fs.readFileSync(file, "utf8").replace(/^\.pragma library\s*$/m, "")
    const names = [...src.matchAll(/^(?:const|function|let|var)\s+([A-Za-z0-9_]+)/gm)].map(m => m[1])
    const ctx = { Qt: { TabFocusReason: 1, Key_Left: 1, Key_Right: 2, Key_Up: 3, Key_Down: 4, Key_Return: 5, Key_Enter: 6, Key_Space: 7 } }
    vm.runInNewContext(src + "\n;globalThis.__lib = {" + names.join(",") + "}", ctx)
    return ctx.__lib
}
const K = load(path.join(root, "puffy/core/keynav.js"))
let n = 0
const test = (name, fn) => { fn(); n++; console.log("ok -", name) }

// a stand-in Item: position in its parent, children, the keys it holds
let focused = null
function item(name, x, y, w, h, extra) {
    const it = Object.assign({ name, x, y, width: w, height: h, visible: true, opacity: 1, enabled: true,
        activeFocusOnTab: false, children: [], parent: null }, extra || {})
    it.mapToItem = (target, px, py) => {
        let ax = px, ay = py
        for (let p = it; p && p !== target; p = p.parent) { ax += p.x; ay += p.y }
        return { x: ax, y: ay }
    }
    it.forceActiveFocus = () => { focused = it }
    return it
}
function add(parent, ...kids) { for (const k of kids) { k.parent = parent; parent.children.push(k) } return parent }
const control = (name, x, y, w, h, extra) => item(name, x, y, w, h, Object.assign({ activeFocusOnTab: true }, extra || {}))

// a panel like the control center: two header buttons, a 2 x 2 grid of tiles, a hidden submenu
const panel = item("panel", 0, 0, 600, 600)
const edit = control("edit", 480, 10, 32, 32), power = control("power", 540, 10, 32, 32)
const a = control("a", 20, 60, 260, 64), b = control("b", 300, 60, 260, 64)
const c = control("c", 20, 140, 260, 64), d = control("d", 300, 140, 260, 64)
const hidden = add(item("submenu", 0, 0, 600, 600, { visible: false }), control("back", 10, 10, 40, 40))
const faded = add(item("fading", 0, 0, 600, 600, { opacity: 0 }), control("ghost", 10, 300, 40, 40))
add(panel, edit, power, a, b, c, d, hidden, faded)

test("only shown, enabled, unfaded controls take the keys", () => {
    assert.deepStrictEqual(Array.from(K.focusables(panel), i => i.name), ["edit", "power", "a", "b", "c", "d"])
})

test("the first arrow with nothing focused goes to the first control", () => {
    focused = null
    assert.ok(K.move(panel, "down", panel))
    assert.strictEqual(focused.name, "edit")
})

test("the arrows follow the grid: across a row, down a column", () => {
    K.move(panel, "right", a); assert.strictEqual(focused.name, "b")
    K.move(panel, "down", a); assert.strictEqual(focused.name, "c")
    K.move(panel, "left", d); assert.strictEqual(focused.name, "c")
    K.move(panel, "up", d); assert.strictEqual(focused.name, "b")
})

test("left / right never jump to a control that isn't level (the header above a tile)", () => {
    focused = null
    assert.strictEqual(K.move(panel, "right", b), false)
    assert.strictEqual(focused, null)
})

test("up from a tile reaches the header button above it", () => {
    K.move(panel, "up", b); assert.strictEqual(focused.name, "edit")
})

test("Enter works the control; Space its toggle when it has one", () => {
    const log = []
    const tile = control("tile", 0, 0, 10, 10, { activate: () => log.push("open"), toggle: () => log.push("switch") })
    const button = control("button", 0, 0, 10, 10, { activate: () => log.push("press") })
    K.handle({ key: 5 }, panel, tile); K.handle({ key: 7 }, panel, tile); K.handle({ key: 7 }, panel, button)
    assert.deepStrictEqual(log, ["open", "switch", "press"])
})

test("a list scrolls to its current row through the view, animated from where it was", () => {
    const anim = { to: null, restart() { this.started = true } }
    const view = { currentIndex: 7, contentY: 0, positionViewAtIndex(i, mode) { assert.strictEqual(mode, 4); this.contentY = 300 } }
    K.scrollToCurrent(view, anim)
    assert.strictEqual(view.contentY, 0)
    assert.strictEqual(anim.to, 300)
    assert.ok(anim.started)
})

console.log("\n" + n + " passed")
