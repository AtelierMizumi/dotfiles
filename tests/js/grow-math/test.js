// Where a panel grows to, and how it gets there from wherever it is.
const assert = require("assert")
const G = require(require("../lib/locate.js")("modules/common/glass/GrowMath.js"))
const area = { x: 0, y: 60, width: 1920, height: 984 }
const tile = y => ({ x: 1488, y, width: 78, height: 78 })

// Beside the phone: its right edge at 1424, level with the tile, inside the area.
assert.deepStrictEqual(G.beside(tile(804), 356, 300, area, 1424), { x: 1068, y: 693, width: 356, height: 300 })
assert.strictEqual(G.beside(tile(1000), 356, 300, area, 1424).y, 744)
assert.strictEqual(G.beside(tile(40), 356, 300, area, 1424).y, 60)
// Taller than the area: starts at its top and is cut to it.
assert.deepStrictEqual(G.beside(tile(500), 356, 2000, area, 1424), { x: 1068, y: 60, width: 356, height: 984 })
// No room on the left (a small screen): pushed back inside.
assert.strictEqual(G.beside(tile(500), 356, 300, area, 200).x, 0)

// Below a bar at the top, above one at the bottom; never another x or width.
const bar = { x: 745, y: 10, width: 430, height: 42 }
assert.deepStrictEqual(G.below(bar, 306, area), { x: 745, y: 10, width: 430, height: 306 })
assert.deepStrictEqual(G.above({ x: 745, y: 1028, width: 430, height: 42 }, 306), { x: 745, y: 764, width: 430, height: 306 })
assert.strictEqual(G.below(bar, 5000, area).height, 1034)

// The way there.
const a = { x: 0, y: 0, width: 80, height: 80 }, b = { x: -300, y: 20, width: 356, height: 300 }
assert.deepStrictEqual(G.mix(a, b, 0), a)
assert.deepStrictEqual(G.mix(a, b, 1), b)
assert.deepStrictEqual(G.mix(a, b, 0.5), { x: -150, y: 10, width: 218, height: 190 })
assert.ok(G.mix(a, b, 1.03).width > 356, "the spring may pass the end a little")
assert.strictEqual(G.mix(b, { x: 0, y: 0, width: 0, height: 0 }, 1.2).width, 0, "but never below nothing")
console.log("grow math passed")
