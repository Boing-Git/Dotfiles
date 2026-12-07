#!/usr/bin/env node
// Checks droplet/places.js (Apps: the first circles keep their places).
//   node scripts/tests/droplet-places.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.resolve(__dirname, "../../droplet/places.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
const ctx = {}
vm.runInNewContext(src + "\n;globalThis.places = places", ctx)
const places = (...a) => Array.from(ctx.places(...a))

const ids = ["a", "b", "c", "d", "e"]

// a first start: the most used this week, then by name
assert.deepStrictEqual(places([], ids, { d: 50, b: 90 }, 3), ["b", "d", "a"])
// no screen time: by name
assert.deepStrictEqual(places(null, ids, null, 3), ["a", "b", "c"])

// a used app keeps its place, even when another is used more now
assert.deepStrictEqual(places(["c", "a", "e"], ids, { a: 1, c: 5, e: 2, b: 999 }, 3), ["c", "a", "e"])
// one not used this week gives its place (only that place) to the most used without one
assert.deepStrictEqual(places(["c", "a", "e"], ids, { c: 5, e: 2, b: 999, d: 10 }, 3), ["c", "b", "e"])
// an app that is gone gives up its place too
assert.deepStrictEqual(places(["c", "x", "e"], ids, { c: 5, e: 2, d: 10 }, 3), ["c", "d", "e"])
// no screen time: nothing loses its place for going unused
assert.deepStrictEqual(places(["c", "a", "e"], ids, null, 3), ["c", "a", "e"])
// more places than were kept: the new ones fill after, nothing moves
assert.deepStrictEqual(places(["c", "a"], ids, { c: 1, a: 1, d: 3 }, 4), ["c", "a", "d", "b"])
// fewer apps than places
assert.deepStrictEqual(places([], ["a", "b"], {}, 9), ["a", "b"])
// never the same app twice
const p = places(["a", "a", "b"], ids, { a: 1, b: 1 }, 3)
assert.strictEqual(new Set(p).size, p.length, p.join())

console.log("droplet places: ok")
