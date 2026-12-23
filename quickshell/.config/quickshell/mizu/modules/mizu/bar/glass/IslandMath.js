// Where the three islands of the glass bar stand, in design pixels. The outer two take their widths from two tables; the
// centre one starts from there and fits the song or the notification it shows.

const WIDE_FROM = 1760
const EDGE = 12
const MARK = 34          // the red mark of a live microphone or screen share, 8 px before the right island
const STEP = 12
const CENTER_MAX = 720
const WIDE = { left: 372, center: 312, right: 503, slots: { resources: 344, status: 113, notifications: 34, privacy: 0 } }
const SMALL = { left: 280, center: 312, right: 343, slots: { resources: 184, status: 113, notifications: 34, privacy: 0 } }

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
    const right = { x: Math.round(screenWidth) - EDGE - w.right, width: w.right }
    const privacy = { x: right.x - (w.right > 0 ? 8 : 0) - MARK, width: MARK }
    // It stands in the middle of the screen, so the nearer neighbour decides how far it may go.
    const half = Math.min(screenWidth / 2 - (EDGE + w.left + EDGE), privacy.x - EDGE - screenWidth / 2)
    const most = Math.max(w.center, Math.min(CENTER_MAX, 2 * Math.floor(half)))
    return {
        left: { x: EDGE, width: w.left },
        center: { width: w.center, max: most },
        right: right,
        privacy: privacy,
        wide: w.wide
    }
}

// The centre island's width for a text that needs `wanted`. It goes in steps, so nearly the same text gives the same width.
function center(places, screenWidth, wanted) {
    const base = places.center.width
    return Math.min(places.center.max, base + STEP * Math.max(0, Math.ceil((wanted - base) / STEP)))
}

if (typeof module !== "undefined") module.exports = { widths, rects, center }
