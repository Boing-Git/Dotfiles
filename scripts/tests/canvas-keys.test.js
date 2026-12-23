#!/usr/bin/env node
// Checks the overview's arrow keys (shared/CanvasOverview.qml: neighbour): the window each lands on.
//   node scripts/tests/canvas-keys.test.js
const fs = require("fs"), path = require("path"), assert = require("assert")
const qml = fs.readFileSync(path.resolve(__dirname, "../../shared/CanvasOverview.qml"), "utf8")
const neighbour = eval("(" + /function neighbour[\s\S]*?\n    }/.exec(qml)[0] + ")")

const w = (name, x, y, w = 100, h = 100) => ({ name, x, y, w, h })
const mid = w("mid", 0, 0), right = w("right", 120, 0), far = w("far", 400, 0), below = w("below", 80, 300), under = w("under", 0, 0)
const all = [mid, right, far, below, under]
const go = (from, dx, dy) => { const n = neighbour(all, from, dx, dy); return n && n.name }

assert.strictEqual(go(mid, 1, 0), "right")            // the nearest, not the furthest
assert.strictEqual(go(right, 1, 0), "far")
assert.strictEqual(go(far, -1, 0), "right")
assert.strictEqual(go(mid, 0, 1), "below")            // a little aside still counts as down
assert.strictEqual(go(below, 0, -1), "right")
assert.strictEqual(go(mid, 0, -1), null)              // nothing that way: stay
assert.strictEqual(go(mid, -1, 0), null)              // (one exactly under it is not "left": Tab reaches it)
console.log("canvas-keys: ok")
