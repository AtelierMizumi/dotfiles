// The colour of the glass. Text on it is always light, so the tint is always dark: the palette gives the hue, and in light
// mode, where its own surface is pale, only that. Channels run from 0 to 1.

const LIGHTEST = 0.175       // HSL lightness

function base(r, g, b) {
    const max = Math.max(r, g, b), min = Math.min(r, g, b), l = (max + min) / 2
    if (l <= LIGHTEST)
        return [r, g, b]
    // Same hue, darker; a pale colour's saturation means little, so it is held back.
    const d = max - min
    const s = Math.min(0.6, d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1)))
    let h = 0
    if (d > 0)
        h = max === r ? ((g - b) / d + 6) % 6 : (max === g ? (b - r) / d + 2 : (r - g) / d + 4)
    const to = 0.12, c = (1 - Math.abs(2 * to - 1)) * s, x = c * (1 - Math.abs(h % 2 - 1)), m = to - c / 2
    const rgb = [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][Math.floor(h) % 6]
    return rgb.map(v => v + m)
}

// How much of it: more over a bright wallpaper. `lightness` is the wallpaper's, 0 to 100.
function alpha(lightness, deep) {
    const t = Math.max(0, Math.min(1, ((Number(lightness) || 0) - 50) / 40))
    return (deep ? 0.78 : 0.64) + (deep ? 0.06 : 0.08) * t
}

if (typeof module !== "undefined") module.exports = { base, alpha }
