// The desktop icons' places and names: shared/desktop/desktop.js. Run: node scripts/tests/desktop-icons.test.js
const fs = require("fs"), vm = require("vm"), assert = require("assert")
const box = vm.createContext({})
vm.runInContext(fs.readFileSync(__dirname + "/../../shared/desktop/desktop.js", "utf8").replace(".pragma library", ""), box)
const same = (a, b) => assert.strictEqual(JSON.stringify(a), JSON.stringify(b))

// down first, then across
same(box.arrange(["a", "b", "c"], {}, 2, 2), { a: [0, 0], b: [0, 1], c: [1, 0] })
// a placed one keeps its cell, the rest go round it
same(box.arrange(["a", "b"], { b: [0, 0] }, 2, 2), { b: [0, 0], a: [0, 1] })
// two in one cell, and one off a smaller screen: each still gets a cell of its own
same(box.arrange(["a", "b", "c"], { a: [1, 1], b: [1, 1], c: [9, 9] }, 2, 2), { a: [1, 1], b: [0, 0], c: [0, 1] })
// more than fit: left out, not stacked
assert.strictEqual(Object.keys(box.arrange(["a", "b", "c"], {}, 1, 2)).length, 2)
same(box.nearest([1, 1], { a: [1, 1] }, 3, 3), [1, 0])
same(box.nearest([2, 2], {}, 3, 3), [2, 2])
assert.strictEqual(box.nearest([0, 0], { a: [0, 0] }, 1, 1), null)

// a widget over the second cell: gone round, also by one that was put there
const full = box.covered([{ x: 30, y: 120, width: 50, height: 60 }], 10, 100, 100, 2, 2)
same(full, { "0,1": true })
same(box.arrange(["a", "b"], { a: [0, 1] }, 2, 2, full), { a: [0, 0], b: [1, 0] })

assert.strictEqual(box.kind("Photo.JPG"), "picture")
assert.strictEqual(box.kind("notes"), "draft")
same(box.entry("[Desktop Entry]\nName=Portal 2\nName[de]=X\nIcon=steam_icon_620\n[Desktop Action a]\nName=No\n"), { name: "Portal 2", icon: "steam_icon_620" })
assert.strictEqual(box.clean(" Work "), "Work")
for (const bad of ["", "  ", "a/b", "..", ".x"]) assert.strictEqual(box.clean(bad), "")
assert.strictEqual(box.fresh("Folder", ["Games"]), "Folder")
assert.strictEqual(box.fresh("Folder", ["Folder", "Folder 2"]), "Folder 3")
assert.strictEqual(box.url("/a b/#1"), "file:///a%20b/%231")
// an open folder: nothing on anything else, all of it inside, the middle free for the name
for (let n = 1; n <= 42; n++) {
    const l = box.rings(n, 108, 116)
    assert.strictEqual(l.spots.length, n)
    l.spots.forEach((s, i) => {
        const far = Math.hypot(s.x + 54 - l.width / 2, s.y + 58 - l.height / 2)
        assert(far > 130 && far + 54 <= l.width / 2, `ring of ${n}: ${i} at ${far}`)
        l.spots.slice(i + 1).forEach(o => assert(Math.hypot(s.x - o.x, s.y - o.y) > 90, `ring of ${n}: two on each other`))
    })
}
assert(box.rings(42, 108, 116).height < 1080)
same(box.rows(5, 10, 20, 3), { spots: [{ x: 0, y: 0 }, { x: 10, y: 0 }, { x: 20, y: 0 }, { x: 0, y: 20 }, { x: 10, y: 20 }], width: 30, height: 40 })
const grid = box.rows(5, 10, 20, 3).spots
same([box.step(grid, 0, 1, 0), box.step(grid, 1, 0, 1), box.step(grid, 2, 1, 0), box.step(grid, -1, 1, 0)], [1, 4, 2, 0])
console.log("desktop icons ok")
