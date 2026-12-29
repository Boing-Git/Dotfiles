// the calendar widget's ISO week number, at the years' ends where it is easy to get wrong
const assert = require("assert"), fs = require("fs"), path = require("path")
const qml = fs.readFileSync(path.join(__dirname, "../../shared/desktop/Widgets/Calender.qml"), "utf8")
const isoWeek = eval("(" + qml.match(/function isoWeek[\s\S]*?\n    }/)[0] + ")")
for (const [y, m, d, week] of [[2026, 12, 4, 49], [2026, 12, 26, 52], [2026, 12, 31, 53], [2027, 1, 3, 53], [2027, 1, 4, 1], [2024, 12, 30, 1], [2026, 7, 1, 27]])
    assert.strictEqual(isoWeek(new Date(y, m - 1, d)), week, `${y}-${m}-${d}`)
console.log("calendar week: ok")
