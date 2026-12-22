.pragma library
// The lit display: a flat rounded rectangle at height z, with a picture stretched over it.
function cap(w, h, r, z) {
    const pos = [Qt.vector3d(0, 0, z)], nor = [Qt.vector3d(0, 0, 1)], uv = [Qt.vector2d(0.5, 0.5)], idx = [], seg = 20
    for (const [sx, sy, a0] of [[1, 1, 0], [-1, 1, 90], [-1, -1, 180], [1, -1, 270]])
        for (let i = 0; i <= seg; i++) {
            const a = (a0 + 90 * i / seg) * Math.PI / 180
            const x = sx * (w / 2 - r) + r * Math.cos(a), y = sy * (h / 2 - r) + r * Math.sin(a)
            pos.push(Qt.vector3d(x, y, z)); nor.push(Qt.vector3d(0, 0, 1)); uv.push(Qt.vector2d(0.5 + x / w, 0.5 + y / h))
        }
    const n = pos.length - 1
    for (let i = 0; i < n; i++)
        idx.push(0, 1 + i, 1 + (i + 1) % n)
    return { pos: pos, nor: nor, idx: idx, uv: uv }
}
