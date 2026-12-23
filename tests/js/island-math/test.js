// The three islands of the glass bar. The outer two take their widths from the screen and from what is switched on, never
// from what they show.
const assert = require("assert")
const I = require(require("../lib/locate.js")("modules/mizu/bar/glass/IslandMath.js"))
const all = { resources: true, status: true, notifications: true, privacy: true }

assert.deepStrictEqual(I.widths(1920, all), { left: 372, center: 312, right: 503, wide: true })
assert.deepStrictEqual(I.widths(1760, all), { left: 372, center: 312, right: 503, wide: true })
assert.deepStrictEqual(I.widths(1759, all), { left: 280, center: 312, right: 343, wide: false })
// A module that is switched off gives its place back, exactly.
assert.strictEqual(I.widths(1920, Object.assign({}, all, { resources: false })).right, 503 - 344)
assert.strictEqual(I.widths(1366, Object.assign({}, all, { resources: false })).right, 343 - 184)
assert.strictEqual(I.widths(1920, Object.assign({}, all, { notifications: false, privacy: false })).right, 503 - 34)
// A missing entry counts as on, as everywhere in the shell.
assert.strictEqual(I.widths(1920, {}).right, 503)
// Everything off: no island at all.
assert.strictEqual(I.widths(1920, { resources: false, status: false, notifications: false, privacy: false }).right, 0)

for (const w of [1280, 1366, 1536, 1600, 1760, 1920, 2560, 3440]) {
    const r = I.rects(w, all)
    assert.strictEqual(r.left.x, 12)
    assert.strictEqual(r.right.x + r.right.width, w - 12)
    assert.ok(Number.isInteger(r.right.x), w + ": on whole pixels")
    // The mark for a live microphone stands before the right island, and never under it.
    assert.strictEqual(r.privacy.x + r.privacy.width, r.right.x - 8)

    // The centre island is the one that fits what it says (the owner's choice, 2026-12-23): between the table's width and
    // the room there is, in steps, so that a slightly different text does not move it.
    assert.strictEqual(I.center(r, w, 0), r.center.width)
    let before = 0
    for (let wanted = 0; wanted < 2000; wanted += 7) {
        const got = I.center(r, w, wanted), x = (w - got) / 2
        assert.ok(got >= before && got % 2 === 0, w + ": grows with the text, evenly on both sides")
        assert.ok(got >= Math.min(wanted, r.center.max), w + ": the text fits while there is room")
        assert.ok(got - wanted < 12 || got === r.center.width, w + ": no more than one step is left empty")
        assert.ok(x - (r.left.x + r.left.width) >= 12, w + ": room on the left")
        assert.ok(r.privacy.x - (x + got) >= 12, w + ": room on the right, with the microphone live")
        before = got
    }
    assert.ok(before <= 720)
}
// A small difference in the text is no difference in the island.
{
    const r = I.rects(1920, all)
    assert.strictEqual(I.center(r, 1920, 410), I.center(r, 1920, 418))
}
console.log("island math passed")
