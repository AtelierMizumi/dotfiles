// Unit tests of OnePlusGesture.js: where a drag on the OnePlus phone's display leads.
// Run: node oneplus_gesture_unit.js   (or tests/test_mizu_js.sh)
const assert = require("assert")
const G = require(require("../lib/locate.js")("modules/mizu/oneplus/OnePlusGesture.js"))
const W = 420, H = 917
const end = (place, x, y, dy) => G.release(place, x, y, dy, W, H)

// ===== from home =====
assert.strictEqual(end("home", 320, 60, 360), "control", "down on the right half")
assert.strictEqual(end("home", 90, 60, 360), "notes", "down on the left half")
assert.strictEqual(end("home", 320, 60, 50), "home", "a short pull falls back")
assert.strictEqual(end("home", 210, 500, -200), "drawer", "up from the middle opens the apps")
assert.strictEqual(end("home", 210, 500, -40), "home", "a nudge up does nothing")
assert.strictEqual(end("home", 210, 900, -200), "away", "up from the bottom edge puts the phone away")

// ===== from anywhere else, the bottom edge leads home =====
for (const place of ["control", "notes", "drawer", "power", "cast"]) {
    assert.strictEqual(end(place, 210, 900, -200), "home", place + ": up from the bottom edge")
    assert.strictEqual(end(place, 210, 900, -20), place, place + ": a nudge from the bottom edge stays")
}
assert.strictEqual(end("control", 210, 500, -200), "home", "a sheet is pushed up from its middle too")
assert.strictEqual(end("control", 210, 500, -30), "control", "a nudge leaves the sheet open")
assert.strictEqual(end("control", 210, 300, 200), "control", "pulling an open sheet further changes nothing")
assert.strictEqual(end("drawer", 210, 120, 200), "home", "the apps are pulled down to close")

assert.strictEqual(end("power", 210, 300, 200), "power", "a drag over the power menu chooses nothing")

// ===== the sheet follows the finger =====
assert.deepStrictEqual(G.follow("home", 320, 60, 210, W, H), { sheet: "control", pull: 0.5 }, "half way down")
assert.deepStrictEqual(G.follow("home", 90, 60, 840, W, H), { sheet: "notes", pull: 1 }, "never past the end")
assert.deepStrictEqual(G.follow("home", 90, 500, -100, W, H), { sheet: "", pull: 0 }, "up pulls no sheet")
assert.deepStrictEqual(G.follow("control", 210, 500, -210, W, H), { sheet: "control", pull: 0.5 }, "pushed half way up")
assert.deepStrictEqual(G.follow("drawer", 210, 120, 100, W, H), { sheet: "", pull: 0 }, "the apps are not a sheet")
console.log("ok")
