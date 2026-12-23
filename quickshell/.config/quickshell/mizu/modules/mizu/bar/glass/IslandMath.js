// Where the three islands of the glass bar stand. Widths are design pixels and come from two tables only.

const WIDE_FROM = 1760
const EDGE = 12
const WIDE = { left: 372, center: 360, right: 544, slots: { resources: 372, status: 113, notifications: 46, privacy: 0 } }
const SMALL = { left: 280, center: 320, right: 344, slots: { resources: 172, status: 113, notifications: 46, privacy: 0 } }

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
