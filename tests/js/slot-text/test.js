// What stands in a fixed slot never needs more room than the slot was made for.
const assert = require("assert")
const S = require(require("../lib/locate.js")("modules/common/glass/SlotText.js"))
const K = 1024, M = 1048576, G = 1073741824

assert.deepStrictEqual(S.rate(0, true), { value: "0", unit: "KB/s" })
assert.deepStrictEqual(S.rate(1, true), { value: "0", unit: "KB/s" })
assert.deepStrictEqual(S.rate(9 * K, true), { value: "9", unit: "KB/s" })
assert.deepStrictEqual(S.rate(876.4 * K, true), { value: "876", unit: "KB/s" })
assert.deepStrictEqual(S.rate(999.7 * K, true), { value: "1,0", unit: "MB/s" })
assert.deepStrictEqual(S.rate(12.24 * M, true), { value: "12,2", unit: "MB/s" })
assert.deepStrictEqual(S.rate(12.24 * M, false), { value: "12.2", unit: "MB/s" })
assert.deepStrictEqual(S.rate(99.97 * M, true), { value: "100", unit: "MB/s" })
assert.deepStrictEqual(S.rate(250 * M, true), { value: "250", unit: "MB/s" })
assert.deepStrictEqual(S.rate(999.8 * M, true), { value: "1,0", unit: "GB/s" })
assert.deepStrictEqual(S.rate(3 * G, true), { value: "3,0", unit: "GB/s" })
for (const bad of [-5, NaN, undefined, null, Infinity, "x"])
    assert.deepStrictEqual(S.rate(bad, true), { value: "0", unit: "KB/s" })
for (let b = 1; b < 90 * G; b *= 1.007) {
    const r = S.rate(b, true)
    assert.ok(r.value.length <= 4, b + " -> " + r.value)
    assert.ok(["KB/s", "MB/s", "GB/s"].includes(r.unit))
}

assert.strictEqual(S.percent(0), "0%")
assert.strictEqual(S.percent(47.6), "48%")
assert.strictEqual(S.percent(100.4), "100%")
assert.strictEqual(S.percent(140), "100%")
assert.strictEqual(S.percent(NaN), "0%")

assert.strictEqual(S.count(0), "")
assert.strictEqual(S.count(9), "9")
assert.strictEqual(S.count(10), "9+")
console.log("slot text passed")
