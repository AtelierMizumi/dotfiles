.pragma library

// Computes perceptual luminance [0..1] over a Canvas 2D region, or -1 if no opaque pixels exist.
function brightness(ctx, x, y, w, h) {
    const d = ctx.getImageData(x, y, w, h).data
    let sum = 0
    let n = 0
    for (let i = 0; i < d.length; i += 4) {
        if (d[i + 3] === 0)
            continue
        const r = Math.pow(d[i] / 255, 2.2)
        const g = Math.pow(d[i + 1] / 255, 2.2)
        const b = Math.pow(d[i + 2] / 255, 2.2)
        sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
        n++
    }
    return n > 0 ? sum / n : -1
}
