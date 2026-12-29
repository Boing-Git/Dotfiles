// the clock widget's timer, stopwatch and alarm: breaks, the next alarm, and how a time is written
const assert = require("assert"), fs = require("fs"), path = require("path")
const js = fs.readFileSync(path.join(__dirname, "../../shared/desktop/timekeeper.js"), "utf8").replace(".pragma library", "")
const { split, nextAlarm, clock, turned, typed } = eval("(() => {" + js + "\nreturn { split, nextAlarm, clock, turned, typed } })()")
const min = 60000
assert.deepStrictEqual(split(7 * min, 25, 0), { resting: false, worked: 7 * min, left: 0 })
assert.deepStrictEqual(split(24 * min, 25, 5), { resting: false, worked: 24 * min, left: min })
assert.deepStrictEqual(split(25 * min, 25, 5), { resting: true, worked: 25 * min, left: 5 * min })
assert.deepStrictEqual(split(31 * min, 25, 5), { resting: false, worked: 26 * min, left: 24 * min })
const at = (d, h, m) => new Date(2026, 11, d, h, m).getTime()
assert.strictEqual(nextAlarm(7 * 60 + 30, at(28, 6, 0)), at(28, 7, 30))
assert.strictEqual(nextAlarm(7 * 60 + 30, at(28, 7, 30)), at(29, 7, 30))   // just rang: tomorrow
assert.strictEqual(nextAlarm(0, at(31, 23, 59)), new Date(2027, 0, 1).getTime())
assert.deepStrictEqual([clock(0), clock(65999), clock(3665000), clock(100, true), clock(60000, true)], ["0:00", "1:05", "1:01:05", "0:01", "1:00"])
assert.deepStrictEqual([turned(350, 10), turned(10, 350), turned(-90, 90)], [20, -20, -180])
assert.deepStrictEqual(["0", "5", "25", "180", "181"].map(d => typed(d, false)), [-1, 5, 25, 180, -1])
assert.deepStrictEqual(["73", "730", "073", "0730", "1230", "2359", "2400"].map(d => typed(d, true)), [-1, 450, -1, 450, 750, 1439, -1])
console.log("timekeeper: ok")
