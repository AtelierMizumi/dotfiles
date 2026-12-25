// Unit tests of InkMath.js: which ink a label wears on a lit (accent, danger, series...) fill.
// The palettes are real ones the palette tool made from wallpapers. In light mode it darkens the accents while the
// outline stays dark, so the outline colour, which every lit key used as its text, sank into the fill (1.2:1).
// Run: node ink_math_unit.js   (or tests/test_mizu_js.sh)
const assert = require("assert")
const IM = require(require("../lib/locate.js")("modules/common/functions/InkMath.js"))

const rgb = hex => ({
    r: parseInt(hex.slice(1, 3), 16) / 255,
    g: parseInt(hex.slice(3, 5), 16) / 255,
    b: parseInt(hex.slice(5, 7), 16) / 255
})
const WHITE = rgb("#ffffff"), BLACK = rgb("#000000")
const ink = (fills, outline, onAccent) => IM.inkOn(fills.map(rgb), [outline, onAccent].map(rgb).concat([WHITE, BLACK]))

// ===== contrast =====
assert.strictEqual(Math.round(IM.contrast(WHITE, BLACK) * 10) / 10, 21, "white on black")
assert.strictEqual(IM.contrast(rgb("#777777"), rgb("#777777")), 1, "a colour on itself")
assert.strictEqual(IM.contrast(WHITE, rgb("#67c1e4")), IM.contrast(rgb("#67c1e4"), WHITE), "order does not matter")

// ===== every palette stays readable on both ends of the lit gradient =====
const palettes = [
    { name: "light navy",   outline: "#18191b", onAccent: "#f9fafa", accent: ["#131e6c", "#4c044d"],
      other: ["#91062c", "#412601", "#2f165a", "#46194d"] },
    { name: "light grey",   outline: "#1b1b1b", onAccent: "#e2e2e2", accent: ["#000000", "#000000"],
      other: ["#ba1a1a", "#3b3b3b", "#5e5e5e"] },
    { name: "dark indigo",  outline: "#1e1f29", onAccent: "#10101c", accent: ["#6d75ea", "#ba5ac6"],
      other: ["#fd4663", "#c47a15", "#9b66e1"] },
    { name: "dark grey",    outline: "#1f1f1f", onAccent: "#1b1b1b", accent: ["#ffffff", "#ffffff"],
      other: ["#ffb4ab", "#e2e2e2", "#c6c6c6"] }
]
for (const p of palettes) {
    for (const fills of [p.accent].concat(p.other.map(c => [c]))) {
        const got = ink(fills, p.outline, p.onAccent)
        for (const f of fills)
            assert.ok(IM.contrast(got, rgb(f)) >= 4.5, p.name + ": ink on " + f + " is " + IM.contrast(got, rgb(f)))
    }
}

// ===== the first readable candidate wins =====
assert.deepStrictEqual(ink(["#67c1e4", "#8fb4f2"], "#1a2027", "#182125"), rgb("#1a2027"),
    "a palette whose outline reads well keeps it: dark themes look as before")
assert.deepStrictEqual(ink(["#131e6c", "#4c044d"], "#18191b", "#f9fafa"), rgb("#f9fafa"),
    "the palette's own accent ink comes before plain white")
assert.deepStrictEqual(ink(["#111111", "#eeeeee"], "#808080", "#000000"), rgb("#808080"),
    "no ink reads on both: the one whose worst case is best")

// ===== soft ink: a subtitle fades only as far as it stays readable =====
const worst = (i, a, fills) => Math.min(...fills.map(f => {
    const mix = k => i[k] * a + f[k] * (1 - a)
    return IM.contrast({ r: mix("r"), g: mix("g"), b: mix("b") }, f)
}))
assert.strictEqual(IM.softAlpha(rgb("#1a2027"), [rgb("#67c1e4")], 0.78), 0.78, "enough contrast: the asked alpha")
for (const p of palettes) {
    const fills = p.accent.map(rgb), i = ink(p.accent, p.outline, p.onAccent)
    const a = IM.softAlpha(i, fills, 0.667)
    assert.ok(a >= 0.667 && a <= 1, p.name + ": alpha in range")
    assert.ok(worst(i, a, fills) >= 4.5, p.name + ": subtitle is " + worst(i, a, fills))
}
assert.strictEqual(IM.softAlpha(rgb("#777777"), [rgb("#808080")], 0.5), 1, "hopeless pair: solid")

// ===== a value that is not a colour must not pick an ink silently =====
assert.throws(() => IM.inkOn(["#131e6c"], [WHITE]), /not a color/, "a hex string has no r, g, b")
assert.throws(() => IM.inkOn([undefined], [WHITE]), /not a color/)

console.log("ink math ok")
