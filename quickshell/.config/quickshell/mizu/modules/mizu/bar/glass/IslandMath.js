// Where the three islands of the glass bar stand. Widths are design pixels and come from two tables only.

const WIDE_FROM = 1760
const EDGE = 12
const WIDE = { left: 372, center: 430, right: 632, slots: { resources: 404, status: 133, notifications: 48, privacy: 28 } }
const SMALL = { left: 280, center: 360, right: 408, slots: { resources: 184, status: 133, notifications: 48, privacy: 28 } }

function widths(screenWidth, modules) {
    const wide = screenWidth >= WIDE_FROM, table = wide ? WIDE : SMALL
    let right = table.right, used = 0
    for (const name of Object.keys(table.slots)) {
        if (modules && modules[name] === false)
            right -= table.slots[name]
        else
            used++
    }
    return { left: table.left, center: table.center, right: used === 0 ? 0 : right, wide: wide }
}

function rects(screenWidth, modules) {
    const w = widths(screenWidth, modules)
    return {
        left: { x: EDGE, width: w.left },
        center: { x: Math.round((screenWidth - w.center) / 2), width: w.center },
        right: { x: Math.round(screenWidth) - EDGE - w.right, width: w.right },
        wide: w.wide
    }
}

if (typeof module !== "undefined") module.exports = { widths, rects }
