// Panes start and end on whole device pixels, whatever the monitor's scale.
const assert = require("assert")
const M = require(require("../lib/locate.js")("modules/common/glass/GlassMath.js"))

assert.strictEqual(M.snap(262.4, 1), 262)
assert.strictEqual(M.snapUp(262.4, 1), 263)
assert.strictEqual(M.snapUp(263, 1), 263)
assert.strictEqual(M.snapUp(100.1, 1.25), 100.8)
assert.strictEqual(M.snapUp(0, 1.25), 0)
assert.strictEqual(M.snapUp(-5, 1), 0)
// Floating point noise is not a reason to grow by a pixel.
assert.strictEqual(M.snapUp(100.8, 1.25), 100.8)
assert.strictEqual(M.snapUp(39.99999999, 1), 40)
assert.strictEqual(M.snapUp(40.00000001, 1), 40)
// No ratio yet (a window that is not on a screen): plain pixels.
assert.strictEqual(M.snap(10.6, 0), 11)
assert.strictEqual(M.snap(10.6, undefined), 11)

// The blur mask is made of whole pixels, so it stays inside the border and never sticks out.
assert.deepStrictEqual(M.blurInset(300, 42, 21), { x: 1, y: 1, width: 298, height: 40, radius: 20 })
assert.deepStrictEqual(M.blurInset(300.7, 42, 60), { x: 1, y: 1, width: 298, height: 40, radius: 20 })
assert.deepStrictEqual(M.blurInset(1, 1, 5), { x: 0, y: 0, width: 0, height: 0, radius: 0 })
assert.deepStrictEqual(M.blurInset(0, 0, 0), { x: 0, y: 0, width: 0, height: 0, radius: 0 })
console.log("glass math passed")
