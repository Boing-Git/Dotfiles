#!/usr/bin/env node
// Checks quickshell/controlcenter/slice.js (the Sensu design's pie slices).
//   node scripts/tests/pie-slice.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.resolve(__dirname, "../../quickshell/controlcenter/slice.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
const ctx = {}
vm.runInNewContext(src + "\n;globalThis.path = path", ctx)
const nums = p => p.match(/-?\d+(\.\d+)?/g).map(Number)

// a slice pointing up from (100, 300): every point lies between the radii, above the centre
const p = ctx.path(100, 300, 150, 230, -90, 20, 4, 12)
assert.ok(p.startsWith("M ") && p.endsWith(" Z"), p)
const xy = nums(p.replace(/A [\d.]+ [\d.]+ 0 0 [01] /g, "A "))
for (let i = 0; i < xy.length; i += 2) {
    const d = Math.hypot(xy[i] - 100, xy[i + 1] - 300)
    assert.ok(d >= 150 - 0.01 && d <= 230 + 0.01, "point " + i / 2 + " at radius " + d)
    assert.ok(xy[i + 1] < 300, "point " + i / 2 + " below the centre")
}
// symmetric about its middle (x = 100)
const xs = xy.filter((_, i) => i % 2 === 0)
assert.ok(Math.abs(Math.min(...xs) - 100 + (Math.max(...xs) - 100)) < 0.05, "not symmetric")
// too narrow for its gap, or inside out: nothing
assert.strictEqual(ctx.path(0, 0, 100, 150, 0, 1, 10, 4), "")
assert.strictEqual(ctx.path(0, 0, 150, 100, 0, 20, 4, 4), "")
// a huge corner radius is clamped, not drawn inside out
assert.ok(!/NaN/.test(ctx.path(0, 0, 100, 120, 0, 30, 4, 999)))
// an M3E track: round at its start, 2 px round at the handle end; both ends stay on the ring
const t = ctx.path(0, 0, 380, 420, 45, 30, 0, 12, 2)
assert.ok(t && !/NaN/.test(t), t)
const txy = nums(t.replace(/A [\d.]+ [\d.]+ 0 0 [01] /g, "A "))
for (let i = 0; i < txy.length; i += 2) {
    const d = Math.hypot(txy[i], txy[i + 1])
    assert.ok(d >= 380 - 0.01 && d <= 420 + 0.01, "track point at radius " + d)
}
// a sliver shorter than its corners is shrunk to fit, not drawn inside out
assert.ok(!/NaN/.test(ctx.path(0, 0, 380, 420, 45, 1, 0, 12, 2)))
console.log("ok - pie slice")
