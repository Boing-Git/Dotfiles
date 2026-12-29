// Checks what a launcher's search box does besides apps (shared/finder.js): sums, the web, files.
const assert = require("assert"), fs = require("fs"), path = require("path")
const F = new Function(fs.readFileSync(path.resolve(__dirname, "../../shared/finder.js"), "utf8").replace(".pragma library", "") + "\nreturn { sum, rows }")()

for (const [sum, answer] of [["12*4", "48"], ["(3+4)/2", "3.5"], ["0.1+0.2", "0.3"], ["7%4", "3"], ["1/0", ""], ["2x3", ""], ["2+", ""], ["alert(1)", ""], ["", ""]])
    assert.strictEqual(F.sum(sum), answer, sum)

const files = [{ name: "my notes.txt", path: "/home/me/my notes.txt" }, { name: "Notes", path: "/home/me/Docs/Notes", folder: true }]
const first = (typed) => F.rows(typed, files, "/home/me")[0]
assert.strictEqual(F.rows("firefox", files, "/home/me"), null, "an app's name is a plain search")
assert.strictEqual(F.rows("/website", files, "/home/me"), null)
assert.deepStrictEqual(first("=12*4").command, ["wl-copy", "--", "48"])
assert.deepStrictEqual(["=3-10", "=010+1", "=100/0.05", "=12//4", "=12/*4*/"].map(t => first(t).label), ["-7", "11", "2000", "12//4", "12/*4*/"])
assert.strictEqual(first("=").command, undefined, "nothing to copy yet")
assert.deepStrictEqual(first("/web Cats & dogs").command, ["xdg-open", "https://www.google.com/search?q=Cats%20%26%20dogs"])
assert.strictEqual(first("/web").command, undefined)
assert.deepStrictEqual(F.rows("./notes", files, "/home/me").map(r => r.note), ["~/Docs/Notes", "~/my notes.txt"], "names that start with it come first")
assert.strictEqual(first("./nothing").command, undefined)
assert.strictEqual(F.rows("./notes", null, "/home/me")[0].command, undefined, "your files are still being read")
console.log("finder: ok")
