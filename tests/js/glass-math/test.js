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
// An eased corner is fuller than a circle of the same radius: the mask, which only knows circles, takes a smaller one.
assert.deepStrictEqual(M.blurInset(356, 300, 40, true), { x: 1, y: 1, width: 354, height: 298, radius: 30 })
assert.deepStrictEqual(M.blurInset(392, 176, 38, true), { x: 1, y: 1, width: 390, height: 174, radius: 28 })
assert.strictEqual(M.blurInset(100, 100, 2, true).radius, 0)
for (const radius of [18, 24, 30, 38, 40, 48]) {
    // Along the corner the mask stays inside the border (offset from the top edge, by distance from the left one).
    const mask = M.blurInset(300, 300, radius, true).radius, n = 2.6
    for (let u = 1.5; u < radius; u += 0.5) {
        const q = 1 - u / radius, border = radius * (1 - Math.pow(1 - Math.pow(q, n), 1 / n))
        const m = Math.max(0, 1 - (u - 1) / mask), edge = 1 + mask * (1 - Math.sqrt(Math.max(0, 1 - m * m)))
        if (edge < mask) assert.ok(edge > border - 0.35, radius + " at " + u + ": " + edge + " < " + border)
    }
}
assert.deepStrictEqual(M.blurInset(1, 1, 5), { x: 0, y: 0, width: 0, height: 0, radius: 0 })
assert.deepStrictEqual(M.blurInset(0, 0, 0), { x: 0, y: 0, width: 0, height: 0, radius: 0 })
console.log("glass math passed")
