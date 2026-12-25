// Turning the phone in the hand, and what its side keys do. Rotations are quaternions [w, x, y, z]; angles are degrees.
// Pure functions; the node tests load them.

const FRONT = [1, 0, 0, 0]
const HOLD = 550            // ms the power key is held for its menu

function mul(a, b) {
    return [a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3], a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2],
            a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1], a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0]]
}
function unit(q) { const n = Math.hypot(q[0], q[1], q[2], q[3]); return q.map(v => v / n) }

// The hand moved by dx, dy: turn about the screen's own axes, so it always goes the way it is pulled.
function turn(q, dx, dy, perPixel) {
    const a = Math.hypot(dx, dy) * perPixel * Math.PI / 180
    if (a === 0)
        return q
    const l = Math.hypot(dx, dy), s = Math.sin(a / 2)
    return unit(mul([Math.cos(a / 2), s * dy / l, s * dx / l, 0], q))
}

// Where a direction on the phone points once it is turned.
function point(q, v) {
    const r = mul(mul(q, [0, v[0], v[1], v[2]]), [q[0], -q[1], -q[2], -q[3]])
    return [r[1], r[2], r[3]]
}
function facesUs(q) { return point(q, [0, 0, 1])[2] > 0 }

// How far it is from facing us upright.
function angle(q) { return 2 * Math.atan2(Math.hypot(q[1], q[2], q[3]), Math.abs(q[0])) * 180 / Math.PI }

// Between two rotations, the short way round.
function blend(a, b, t) {
    let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
    const e = d < 0 ? b.map(v => -v) : b
    d = Math.min(1, Math.abs(d))
    const h = Math.acos(d)
    if (h < 1e-5)
        return e.slice()
    const p = Math.sin((1 - t) * h) / Math.sin(h), r = Math.sin(t * h) / Math.sin(h)
    return unit(a.map((v, i) => v * p + e[i] * r))
}

// How large the phone stands, from its height on the screen and the height it is drawn for. Close to 1 it is exactly 1: then
// every pixel of its display is one of the monitor's, and thin lines and small text stay sharp.
function standing(room, design) {
    const k = Math.min(1.4, room / design)
    return Math.abs(k - 1) <= 0.06 ? 1 : k
}

function powerKey(ms) { return ms >= HOLD ? "menu" : "screen" }
function volumeKey(middle, y) { return y >= middle ? 1 : -1 }

if (typeof module !== "undefined")
    module.exports = { FRONT, HOLD, turn, point, facesUs, angle, blend, powerKey, volumeKey, standing }
