// The three islands of the glass bar: their widths come from the screen and from what is switched on, never from what
// they show.
const assert = require("assert")
const I = require(require("../lib/locate.js")("modules/mizu/bar/glass/IslandMath.js"))
const all = { resources: true, status: true, notifications: true, privacy: true }

assert.deepStrictEqual(I.widths(1920, all), { left: 372, center: 430, right: 632, wide: true })
assert.deepStrictEqual(I.widths(1760, all), { left: 372, center: 430, right: 632, wide: true })
assert.deepStrictEqual(I.widths(1759, all), { left: 280, center: 360, right: 408, wide: false })
// A module that is switched off gives its place back, exactly.
assert.strictEqual(I.widths(1920, Object.assign({}, all, { resources: false })).right, 632 - 404)
assert.strictEqual(I.widths(1366, Object.assign({}, all, { resources: false })).right, 408 - 184)
assert.strictEqual(I.widths(1920, Object.assign({}, all, { notifications: false, privacy: false })).right, 632 - 76)
// A missing entry counts as on, as everywhere in the shell.
assert.strictEqual(I.widths(1920, {}).right, 632)
// Everything off: no island at all.
assert.strictEqual(I.widths(1920, { resources: false, status: false, notifications: false, privacy: false }).right, 0)

for (const w of [1280, 1366, 1536, 1600, 1760, 1920, 2560, 3440]) {
    const r = I.rects(w, all)
    assert.strictEqual(r.left.x, 12)
    assert.strictEqual(r.right.x + r.right.width, w - 12)
    assert.ok(Math.abs(r.center.x + r.center.width / 2 - w / 2) <= 0.5, w + ": centred")
    assert.ok(Number.isInteger(r.center.x) && Number.isInteger(r.right.x), w + ": on whole pixels")
    assert.ok(r.center.x - (r.left.x + r.left.width) >= 12, w + ": room on the left")
    assert.ok(r.right.x - (r.center.x + r.center.width) >= 12, w + ": room on the right")
}
console.log("island math passed")
