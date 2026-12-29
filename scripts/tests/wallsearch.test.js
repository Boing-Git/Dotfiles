// finding wallpapers by what is typed: names, what is in them, and their colours
const assert = require("assert"), fs = require("fs"), path = require("path")
const js = fs.readFileSync(path.join(__dirname, "../../shared/desktop/wallsearch.js"), "utf8").replace(".pragma library", "")
const { search, hues } = eval("(() => {" + js + "\nreturn { search, hues } })()")
const all = ["/w/Tokyo street.png", "/w/lake.jpg", "/w/old street.png", "/w/red car.png", "/w/plain.png", "/w/toString.png"]
const seen = {
    "/w/Tokyo street.png": { color: "#2040c0", palette: [["#2040c0", 0.6], ["#008080", 0.02]] },
    "/w/lake.jpg": { color: "#108484", palette: [["#108484", 0.9]] },
    "/w/old street.png": { color: "#808080", palette: [["#808080", 1]] },
    "/w/red car.png": { color: "#d02020", palette: [["#d02020", 0.5], ["#018181", 0.5]] }
}
const find = q => search(all, seen, q).map(p => p.slice(3))
assert.strictEqual(search(all, seen, "  "), all)                                   // nothing typed: all of them
assert.deepStrictEqual(find("STREET"), ["Tokyo street.png", "old street.png"])
assert.deepStrictEqual(find("street old"), ["old street.png"])                       // every word, in any order
assert.deepStrictEqual(find("city"), ["Tokyo street.png", "old street.png"])          // of a kind
assert.deepStrictEqual(find("blue"), ["Tokyo street.png"])                            // by its main colour
assert.deepStrictEqual(find("city blue"), ["Tokyo street.png"])
assert.deepStrictEqual(find("red"), ["red car.png"])
assert.deepStrictEqual(find("teal").sort(), ["lake.jpg", "red car.png"])              // near enough; a speck of it isn't
assert.deepStrictEqual(find("#d02020"), ["red car.png"])
assert.deepStrictEqual(find("#d22"), ["red car.png"])
assert.deepStrictEqual(find("grey"), ["old street.png"])
assert.deepStrictEqual(find("zebra"), [])
assert.deepStrictEqual(find("constructor"), [])                                      // not one of JavaScript's own names
assert.deepStrictEqual(search(all, {}, "blue"), [])                                  // no colours read yet
assert.deepStrictEqual([hues("#000000"), hues("#ffffff"), hues("")], [["dark", "grey", "gray"], ["light", "grey", "gray"], []])
console.log("wallsearch: ok")
