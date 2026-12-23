// The Wallpaper Maker's recipes (shared/wallmaker/recipes.js): whatever comes in, what's drawn is whole and
// in range, and shuffling keeps the picture's size. Run: node scripts/tests/wallmaker.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../../shared/wallmaker/recipes.js"), "utf8").replace(".pragma library", "")
const R = vm.runInNewContext(src + "\n;({ PALETTES, COLOURS, DEFAULTS, RANGES, KINDS, DISCS, clean, withPalette, newHills, newColours, surprise, hex, luma, sizeOf, nameOf })")
const same = (a, b) => assert.strictEqual(JSON.stringify(a), JSON.stringify(b))

function whole(r) {
    same(Object.keys(r).sort(), Object.keys(R.DEFAULTS).sort())
    for (const k in R.RANGES) assert(r[k] >= R.RANGES[k][0] && r[k] <= R.RANGES[k][1], k + " " + r[k])
    for (const k of R.COLOURS) assert(/^#[0-9a-f]{6}$/.test(r[k]), k + " " + r[k])
    assert(R.KINDS.includes(r.kind) && R.DISCS.includes(r.disc))
}
for (const bad of [null, 5, "x", {}, { hills: 99, level: -4, seed: NaN, kind: "cubes", disc: 3, skyTop: "red", size: "9k", palette: "nope" }]) whole(R.clean(bad))
same(R.clean({ hills: 99 }).hills, 12)
same(R.hex("1C2C54"), "#1c2c54")
same(R.hex("#12345"), "")

// the same numbers every run
let n = 7
const rnd = () => (n = (n * 16807) % 2147483647) / 2147483647
let r = R.clean({ size: "4k" })
for (let i = 0; i < 400; i++) {
    r = [R.surprise, R.newHills, R.newColours][i % 3](r, rnd)
    whole(r)
    assert.strictEqual(r.size, "4k")
    // the nearest hill is darker than the horizon, or the layers don't read
    assert(R.luma(r.nearHill) + 0.12 < R.luma(r.horizon), JSON.stringify(r))
}
for (const p of R.PALETTES) { const q = R.withPalette(r, p.id); whole(q); same(q.palette, p.id); same(R.clean(q), q) }
same(R.sizeOf(R.clean({}), [100, 50]), [100, 50])
same(R.nameOf(R.clean({ kind: "peaks" })), "blue-hour-peaks")
console.log("wallmaker recipes: ok")
