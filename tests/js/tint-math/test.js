// The glass stays dark enough for light text over any wallpaper and with any palette.
const assert = require("assert")
const T = require(require("../lib/locate.js")("modules/common/glass/TintMath.js"))
const hex = h => [1, 3, 5].map(i => parseInt(h.substr(i, 2), 16) / 255)
const lum = c => { const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]) }
const contrast = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05) }
const over = (top, alpha, below) => top.map((v, i) => v * alpha + below[i] * (1 - alpha))

for (const housing of ["#091b4f", "#dfe6ee", "#ffffff", "#000000", "#f4c542", "#1c1f24", "#ff2020", "#7aa7ff"]) {
    const base = T.base(...hex(housing))
    for (const wall of [0, 50, 90, 100]) {
        const white = [1, 1, 1], rest = T.alpha(wall, false), deep = T.alpha(wall, true)
        assert.ok(rest >= 0.6 && rest <= 0.76 && deep > rest && deep <= 0.86, "alphas " + rest + " " + deep)
        // The brightest thing that can be behind it is white.
        assert.ok(contrast(white, over(base, rest, white)) >= 4.5, housing + " at rest: " + contrast(white, over(base, rest, white)).toFixed(2))
        const soft = over([0.91, 0.94, 1], 0.86, over(base, deep, white))
        assert.ok(contrast(soft, over(base, deep, white)) >= 4.5, housing + " soft text on a panel")
    }
}
// A dark tint the palette chose is kept as it is.
assert.deepStrictEqual(T.base(...hex("#091b4f")).map(v => Math.round(v * 255)), [9, 27, 79])
console.log("tint math passed")
