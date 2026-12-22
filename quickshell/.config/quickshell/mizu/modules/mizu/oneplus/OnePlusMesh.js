.pragma library
// A phone body: rounded rectangle contour (counter-clockwise from the front) swept through a bevelled profile.
function contour(w, h, r, seg) {
    const c = [[1, 1, 0], [-1, 1, 90], [-1, -1, 180], [1, -1, 270]], out = []
    for (const [sx, sy, a0] of c)
        for (let i = 0; i <= seg; i++) {
            const a = (a0 + 90 * i / seg) * Math.PI / 180
            out.push([sx * (w / 2 - r), sy * (h / 2 - r), Math.cos(a), Math.sin(a)])
        }
    return out
}
function frame(w, h, r, t, b) {
    const C = contour(w, h, r, 20), prof = [], pos = [], nor = [], idx = []
    for (let i = 0; i <= 8; i++) { const a = Math.PI / 2 * (1 - i / 8); prof.push([b - b * Math.cos(a), t / 2 - b + b * Math.sin(a), Math.cos(a), Math.sin(a)]) }
    for (let i = 0; i <= 8; i++) { const a = -Math.PI / 2 * i / 8; prof.push([b - b * Math.cos(a), -t / 2 + b + b * Math.sin(a), Math.cos(a), Math.sin(a)]) }
    for (const [s, z, nr, nz] of prof)
        for (const [cx, cy, nx, ny] of C) {
            pos.push(Qt.vector3d(cx + (r - s) * nx, cy + (r - s) * ny, z))
            nor.push(Qt.vector3d(nx * nr, ny * nr, nz))
        }
    const n = C.length
    for (let j = 0; j < prof.length - 1; j++)
        for (let i = 0; i < n; i++) {
            const a = j * n + i, d = j * n + (i + 1) % n
            idx.push(a, a + n, d + n, a, d + n, d)
        }
    return { pos: pos, nor: nor, idx: idx, uv: [] }
}
// A flat rounded cap at height z; `back` faces away and mirrors the picture so it reads right from behind.
function cap(w, h, r, z, back) {
    const C = contour(w, h, r, 20), n = C.length, s = back ? -1 : 1
    const pos = [Qt.vector3d(0, 0, z)], nor = [Qt.vector3d(0, 0, s)], uv = [Qt.vector2d(0.5, 0.5)], idx = []
    for (const [cx, cy, nx, ny] of C) {
        const x = cx + r * nx, y = cy + r * ny
        pos.push(Qt.vector3d(x, y, z)); nor.push(Qt.vector3d(0, 0, s)); uv.push(Qt.vector2d(0.5 + s * x / w, 0.5 + y / h))
    }
    for (let i = 0; i < n; i++) { const a = 1 + i, b = 1 + (i + 1) % n; back ? idx.push(0, b, a) : idx.push(0, a, b) }
    return { pos: pos, nor: nor, idx: idx, uv: uv }
}
