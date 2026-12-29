// The small desktop cards' sums (shared/desktop/Widgets/cards.js)
const fs = require("fs"), path = require("path"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../../shared/desktop/Widgets/cards.js"), "utf8").replace(/^\.pragma.*$/m, "")
const C = new Function(src + "; return { sky, day, week, drink }")()

assert.deepStrictEqual([0, 2, 3, 45, 61, 75, 81, 95].map(c => C.sky(c, true)[1]), ["Clear", "Partly cloudy", "Cloudy", "Fog", "Rain", "Snow", "Showers", "Thunderstorm"])
assert.strictEqual(C.sky(0, false)[0], "clear_night")
const monday = new Date(2026, 11, 28, 23, 59)
assert.strictEqual(C.day(monday), "2026-12-28")
const w = C.week(monday)
assert.deepStrictEqual([w[0].key, w[1].today, w[6].key], ["2026-12-27", true, "2027-01-02"])   // over the new year
let d = C.drink({ "2026-12-01": 9, "2026-12-27": 3 }, monday, 1)
assert.deepStrictEqual(d, { "2026-12-27": 3, "2026-12-28": 1 })
assert.strictEqual(C.drink(C.drink(d, monday, -1), monday, -1)["2026-12-28"], 0)   // never below none
console.log("desktop cards ok")
