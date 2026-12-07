#!/usr/bin/env node
// Checks shared/music.js (through droplet/music.js; Droplet's Media circle and Dial-E's album art
// stretched by the music: high pitches at the screen's 12 o'clock).
//   node scripts/tests/droplet-music.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.resolve(__dirname, "../../droplet/music.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
const ctx = {}
vm.runInNewContext(src + "\n;globalThis.blob = blob", ctx)

// the points the curve passes through: the M one, then each C's end
const through = d => {
    const out = [d.match(/^M (\S+) (\S+)/).slice(1).map(Number)]
    for (const c of d.matchAll(/C \S+ \S+ \S+ \S+ (\S+) (\S+)/g)) out.push([+c[1], +c[2]])
    return out
}
const radii = d => through(d).map(([x, y]) => Math.hypot(x - 100, y - 100))
const n = 48, at = clock => Math.round(clock / 12 * n) % n   // the point at that o'clock

// nothing playing: no outline
assert.strictEqual(ctx.blob(100, 100, 50, [], 0.2, n), "")
// silence: a circle
for (const r of radii(ctx.blob(100, 100, 50, [0, 0, 0, 0], 0.2, n))) assert.ok(Math.abs(r - 50) < 0.01, r)
// only the lowest bar: 6 o'clock stretches all the way, 12 o'clock not at all
const bass = radii(ctx.blob(100, 100, 50, [1, 0, 0, 0], 0.2, n))
assert.ok(Math.abs(bass[at(6)] - 60) < 0.01 && Math.abs(bass[at(12)] - 50) < 0.01, bass)
// only the highest: 12 o'clock
const high = radii(ctx.blob(100, 100, 50, [0, 0, 0, 1], 0.2, n))
assert.ok(Math.abs(high[at(12)] - 60) < 0.01 && Math.abs(high[at(6)] - 50) < 0.01, high)
// 12 o'clock is up (smaller y), and the two sides are alike (3 and 9 o'clock)
const pts = through(ctx.blob(100, 100, 50, [0.2, 0.9, 0.4, 0.7], 0.2, n))
assert.ok(pts[at(12)][1] < 100 && pts[at(6)][1] > 100)
assert.ok(Math.abs(radii(ctx.blob(100, 100, 50, [0.2, 0.9, 0.4, 0.7], 0.2, n))[at(3)]
                 - radii(ctx.blob(100, 100, 50, [0.2, 0.9, 0.4, 0.7], 0.2, n))[at(9)]) < 0.01)
// out-of-range levels are kept to the most it may stretch
for (const r of radii(ctx.blob(100, 100, 50, [5, 5], 0.2, n))) assert.ok(r <= 60.01, r)

// a shape of its own (Dial-E's art): silence leaves its outline as it is
const base = Array.from({ length: n }, (_, i) => 0.8 + 0.2 * (i % 2))
const own = radii(ctx.blob(100, 100, 50, [0, 0], 0.2, n, base))
for (let i = 0; i < n; i++) assert.ok(Math.abs(own[i] - 50 * base[i]) < 0.01, own[i])
// turned half round (the art spins): the shape's own 6 o'clock is at the top, so the highest
// pitch stretches it there, not at its own 12 o'clock
const turned = radii(ctx.blob(100, 100, 50, [0, 0, 0, 1], 0.2, n, null, 180))
assert.ok(Math.abs(turned[at(6)] - 60) < 0.01 && Math.abs(turned[at(12)] - 50) < 0.01, turned)
// a quarter turn: the shape's 9 o'clock is on top; any turn (negative too) gives a closed outline
const quarter = radii(ctx.blob(100, 100, 50, [0, 0, 0, 1], 0.2, n, null, 90))
assert.ok(Math.abs(quarter[at(9)] - 60) < 0.01, quarter)
assert.ok(!ctx.blob(100, 100, 50, [0.3, 0.6], 0.2, n, null, -725).includes("NaN"))

console.log("droplet music: ok")
