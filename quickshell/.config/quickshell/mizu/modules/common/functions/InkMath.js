// Which ink a label wears on a coloured fill, by WCAG contrast.
//
// Colours are anything with r, g and b in 0..1 (a QML color, or a plain object in the tests). A "#rrggbb" string has
// none of them, so callers turn it into a color first; passing one throws instead of quietly picking an ink.

// Small text needs this much against what is behind it.
var READABLE = 4.5

function luminance(c) {
    if (!c || !isFinite(c.r) || !isFinite(c.g) || !isFinite(c.b))
        throw new Error("InkMath: not a color: " + c)
    function linear(v) {
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
}

function contrast(a, b) {
    const la = luminance(a), lb = luminance(b)
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
}

// The lowest contrast of `ink` over all the fills (both ends of a gradient), at the given opacity.
function worst(ink, fills, alpha) {
    let low = 21
    for (const f of fills) {
        const seen = alpha >= 1 ? ink : {
            r: ink.r * alpha + f.r * (1 - alpha),
            g: ink.g * alpha + f.g * (1 - alpha),
            b: ink.b * alpha + f.b * (1 - alpha)
        }
        low = Math.min(low, contrast(seen, f))
    }
    return low
}

// The first candidate that is readable on every fill; when none is, the one whose worst case is best.
function inkOn(fills, candidates) {
    let best = candidates[0], bestWorst = 0
    for (const c of candidates) {
        const w = worst(c, fills, 1)
        if (w >= READABLE)
            return c
        if (w > bestWorst) {
            best = c
            bestWorst = w
        }
    }
    return best
}

// The opacity for quieter text (a subtitle): `alpha`, raised just enough to stay readable on every fill.
function softAlpha(ink, fills, alpha) {
    for (let a = alpha; a < 1; a += 0.02) {
        if (worst(ink, fills, a) >= READABLE)
            return a
    }
    return 1
}

// node tests can require() this file; QML's engine has no `module`.
if (typeof module !== "undefined")
    module.exports = { contrast, inkOn, softAlpha }
