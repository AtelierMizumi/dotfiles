// Which lyric is on, when the next one comes, and that no word timing is invented.
const assert = require("assert")
const L = require(require("../lib/locate.js")("modules/mizu/desktopWidgets/faces/LyricsRows.js"))
const lines = [{ t: 5, text: "một" }, { t: 9, text: "hai" }, { t: 12, text: "" }, { t: 20, text: "ba" }, { t: 20, text: "(ba)" }]
const near = (a, b) => assert.ok(Math.abs(a - b) < 1e-9, a + " is not " + b)

assert.strictEqual(L.at(lines, 0), -1)
assert.strictEqual(L.at(lines, 5 - L.LEAD), 0)          // in place just before it is sung
assert.strictEqual(L.at(lines, 8), 0)
assert.strictEqual(L.at(lines, 9), 1)
assert.strictEqual(L.at(lines, 20), 4)                  // two at once: the later
assert.strictEqual(L.at(lines, 999), 4)
assert.strictEqual(L.at([], 3), -1)

near(L.wait(lines, 0), 5 - L.LEAD)
near(L.wait(lines, 8), 1 - L.LEAD)
assert.strictEqual(L.wait(lines, 30), -1)
assert.strictEqual(L.wait([], 0), -1)

assert.strictEqual(L.gap(lines, 0), true)
assert.strictEqual(L.gap(lines, 6), false)
assert.strictEqual(L.gap(lines, 15), true)
assert.strictEqual(L.gap([], 15), false)

assert.strictEqual(L.timed({ t: 1, text: "a b" }), false)
assert.strictEqual(L.timed({ t: 1, text: "a b", marks: [] }), false)
assert.strictEqual(L.timed({ t: 1, text: "a b", marks: [{ cs: 0, t: 1 }, { cs: 1, t: 2 }] }), true)
assert.strictEqual(L.timed(undefined), false)

assert.deepStrictEqual(L.sung({ from: 4, to: 6 }, 3), { part: 0, start: 1, rest: 2 })
assert.deepStrictEqual(L.sung({ from: 4, to: 6 }, 5), { part: 0.5, start: 0, rest: 1 })
assert.deepStrictEqual(L.sung({ from: 4, to: 6 }, 7), { part: 1, start: 0, rest: 0 })
assert.strictEqual(L.sung({ from: 4, to: 4 }, 4).part, 1)

assert.strictEqual(L.fit(500, 800), 1)
near(L.fit(900, 810), 0.9)
assert.strictEqual(L.fit(5000, 800), 0.8)
console.log("lyrics rows passed")
