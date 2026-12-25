// Whole device pixels for the glass (GlassPane.qml). `ratio` is the screen's device pixel ratio.

function usable(ratio) { return ratio > 0 ? ratio : 1 }
function tidy(value) { return Math.round(value * 1e6) / 1e6 }

function snap(value, ratio) {
    const r = usable(ratio)
    return tidy(Math.round(value * r) / r)
}

// The next whole pixel up: a width that must not cut its content. Noise far below a pixel does not count.
function snapUp(value, ratio) {
    const r = usable(ratio)
    return Math.max(0, tidy(Math.ceil(value * r - 1e-4) / r))
}

// The compositor's blur mask has no soft edge, so it ends one pixel inside the border, which covers its steps.
// `eased`: the border's corner is the fuller one (Glass.power). 0.81 r - 3 is the circle that fits just inside it; two more
// make up for the rounding of the mask at 125 and 150 %, which is not the same in every corner.
function blurInset(width, height, radius, eased) {
    const w = Math.floor(width) - 2, h = Math.floor(height) - 2
    if (w <= 0 || h <= 0)
        return { x: 0, y: 0, width: 0, height: 0, radius: 0 }
    const corner = eased ? Math.ceil(0.81 * radius - 1) : radius - 1
    return { x: 1, y: 1, width: w, height: h, radius: Math.max(0, Math.floor(Math.min(corner, w / 2, h / 2))) }
}

if (typeof module !== "undefined") module.exports = { snap, snapUp, blurInset }
