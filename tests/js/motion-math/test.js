// How far controls give and spring back, at each level of settings "motion.bounce".
const assert = require("assert")
const M = require(require("../lib/locate.js")("modules/common/glass/MotionMath.js"))

// How far an OutBack passes its end, as a share of the way.
const peak = s => 4 * s ** 3 / (27 * (s + 1) ** 2)
const { calm, medium, strong } = M.LEVELS
assert.ok(peak(calm.panel) < 0.03 && peak(medium.panel) < 0.055 && peak(strong.panel) < 0.08, "a panel only ever passes by a little")
assert.ok(Math.abs(peak(medium.bounce) - 0.1) < 0.005)
for (const key of ["panel", "bounce", "squash", "rubber"]) assert.ok(calm[key] <= medium[key] && medium[key] <= strong[key], key)
assert.strictEqual(calm.rubber, 0)

// An unknown word is the default, and reduced motion wins over every level.
assert.strictEqual(M.level("nonsense", false), medium)
const still = M.level("strong", true)
assert.strictEqual(still.squash, 0)
assert.strictEqual(still.rubber, 0)

// Rubber: gives less the further it is pulled, never past the limit, the same both ways.
assert.strictEqual(M.rubber(0, 24, 0.35), 0)
assert.strictEqual(M.rubber(100, 24, 0), 0)
assert.ok(M.rubber(20, 24, 0.35) > M.rubber(10, 24, 0.35))
assert.ok(M.rubber(10, 24, 0.35) < 10)
assert.ok(M.rubber(1e6, 24, 0.35) <= 24)
assert.strictEqual(M.rubber(-40, 24, 0.35), -M.rubber(40, 24, 0.35))

// A thing dragged past its range: exact inside, giving outside.
assert.strictEqual(M.pull(50, 12, 100, 40, 0.35), 50)
assert.ok(M.pull(140, 12, 100, 40, 0.35) > 100 && M.pull(140, 12, 100, 40, 0.35) < 140)
assert.ok(M.pull(-20, 12, 100, 40, 0.35) < 12)
assert.strictEqual(M.pull(140, 12, 100, 40, 0), 100)
