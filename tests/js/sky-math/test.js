// The sun's way across the day, and which picture it is today.
const assert = require("assert")
const S = require(require("../lib/locate.js")("modules/mizu/desktopWidgets/faces/SkyMath.js"))
assert.strictEqual(S.minutes("06:08 AM"), 368)
assert.strictEqual(S.minutes("05:21 PM"), 1041)
assert.strictEqual(S.minutes("12:10 AM"), 10)
assert.strictEqual(S.minutes("12:10 PM"), 730)
for (const bad of ["", null, "soon"]) assert.strictEqual(S.minutes(bad), -1)

assert.deepStrictEqual(S.sun(600, 368, 1041), { up: true, share: (600 - 368) / (1041 - 368), next: "set", left: 441 })
assert.deepStrictEqual(S.sun(100, 368, 1041), { up: false, share: 0, next: "rise", left: 268 })
assert.deepStrictEqual(S.sun(1200, 368, 1041), { up: false, share: 1, next: "rise", left: 608 })
assert.strictEqual(S.sun(600, -1, 1041), null)
assert.strictEqual(S.sun(600, 1041, 368), null)

assert.strictEqual(S.span(160, true), "2 giờ 40")
assert.strictEqual(S.span(120, true), "2 giờ")
assert.strictEqual(S.span(25, true), "25 phút")
assert.strictEqual(S.span(160, false), "2 h 40")

// The lit part of the arc ends where the sun is, on the same curve.
const whole = [8, 82, 172, -56, 336, 82]
assert.deepStrictEqual(S.upTo(whole, 1), { cx: 172, cy: -56, x: 336, y: 82 })
assert.deepStrictEqual(S.upTo(whole, 0), { cx: 8, cy: 82, x: 8, y: 82 })
assert.strictEqual(S.upTo(whole, 0.5).x, 172)
assert.strictEqual(S.upTo(whole, 0.5).y, 13)

// One picture a day, the next one on a click, round and round.
assert.strictEqual(S.pick(0, 5, 0), -1)
assert.strictEqual(S.pick(3, 5, 0), 2)
assert.strictEqual(S.pick(3, 5, 1), 0)
assert.strictEqual(S.pick(3, 6, 0), 0)
assert.strictEqual(S.day(new Date(2026, 11, 24, 0, 5)), S.day(new Date(2026, 11, 24, 23, 55)))
assert.strictEqual(S.day(new Date(2026, 11, 25)), S.day(new Date(2026, 11, 24)) + 1)
