// Unit tests of OnePlusSpin.js: turning the phone in the hand, and what its side keys do.
// Run: node oneplus_spin_unit.js   (or tests/test_mizu_js.sh)
const assert = require("assert")
const S = require(require("../lib/locate.js")("modules/mizu/oneplus/OnePlusSpin.js"))
const near = (a, b, why) => assert.ok(Math.abs(a - b) < 1e-6, `${why}: ${a} is not ${b}`)

// ===== it turns the way the hand pulls =====
const right = S.point(S.turn(S.FRONT, 90, 0, 1), [0, 0, 1])
near(right[0], 1, "pulled right by 90 degrees, the display looks right"); near(right[2], 0, "and no longer at us")
const down = S.point(S.turn(S.FRONT, 0, 90, 1), [0, 0, 1])
near(down[1], -1, "pulled down, the display looks down")

// ===== freely: always about the screen's own axes, all the way round, never stuck =====
let q = S.turn(S.FRONT, 0, 90, 1)
q = S.turn(q, 90, 0, 1)
near(S.point(q, [0, 0, 1])[1], -1, "a sideways pull spins it about the screen's upright, however it is tipped")
near(Math.abs(S.point(q, [0, 1, 0])[0]), 1, "so its top now points sideways")
q = S.FRONT
for (let i = 0; i < 1000; i++) q = S.turn(q, 7, 3, 1)
near(Math.hypot(...q), 1, "a long inspection does not deform it")
q = S.FRONT
for (let i = 0; i < 4; i++) q = S.turn(q, 90, 0, 1)
near(S.angle(q), 0, "four quarter turns are none")

// ===== the way back =====
const back = S.turn(S.FRONT, 170, 0, 1)
near(S.angle(S.blend(back, S.FRONT, 1)), 0, "it ends facing us")
near(S.angle(S.blend(back, S.FRONT, 0.5)), 85, "half way is half the angle")
near(S.angle(S.blend(S.turn(S.FRONT, 190, 0, 1), S.FRONT, 0.5)), 85, "it takes the short way round")
assert.ok(S.facesUs(S.turn(S.FRONT, 80, 0, 1)) && !S.facesUs(S.turn(S.FRONT, 100, 0, 1)), "which side is shown")

// ===== the key on the side =====
assert.strictEqual(S.powerKey(120), "screen", "a short press: display on or off")
assert.strictEqual(S.powerKey(S.HOLD), "menu", "held: the power menu")
assert.strictEqual(S.volumeKey(170, 170 + 20), 1, "its upper half is louder")
assert.strictEqual(S.volumeKey(170, 170 - 20), -1, "its lower half is quieter")

// ===== how large it stands =====
assert.strictEqual(S.standing(1080 - 112, 937), 1, "on a 1080p monitor one of its pixels is one of the monitor's")
assert.strictEqual(S.standing(720 - 112, 937), 608 / 937)
assert.strictEqual(S.standing(2000, 937), 1.4)
console.log("ok")
