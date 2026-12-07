#!/usr/bin/env node
// Checks droplet/clock.js (the desktop clock's week of the year, ISO 8601).
//   node scripts/tests/droplet-clock.test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.resolve(__dirname, "../../droplet/clock.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
const ctx = {}
vm.runInNewContext(src + "\n;globalThis.week = week", ctx)
const w = (y, m, d) => ctx.week(new Date(y, m - 1, d, 12))

assert.strictEqual(w(2026, 12, 7), 50)      // a Monday
assert.strictEqual(w(2026, 12, 6), 49)      // the Sunday before it
assert.strictEqual(w(2026, 1, 1), 1)        // a Thursday: week 1
assert.strictEqual(w(2025, 12, 29), 1)      // the Monday of that week: still week 1 (of 2026)
assert.strictEqual(w(2027, 1, 1), 53)       // a Friday: the last week of 2026
assert.strictEqual(w(2021, 1, 3), 53)       // a Sunday: week 53 of 2020
assert.strictEqual(w(2021, 1, 4), 1)
assert.strictEqual(w(2024, 12, 30), 1)      // a Monday: week 1 of 2025
// late in the day stays the same day
assert.strictEqual(ctx.week(new Date(2026, 11, 6, 23, 59)), 49)

console.log("droplet clock: ok")
