// Where a GrowPanel (GrowPanel.qml) goes, and every step on the way. A rect is { x, y, width, height }.

function between(value, low, high) { return Math.max(low, Math.min(high, value)) }

// Level with `tile`, its right edge at `right`, kept inside `area`.
function beside(tile, panelWidth, panelHeight, area, right) {
    const height = Math.min(panelHeight, area.height)
    const middle = tile.y + tile.height / 2
    return {
        x: Math.round(between(right - panelWidth, area.x, Math.max(area.x, area.x + area.width - panelWidth))),
        y: Math.round(between(middle - height / 2, area.y, area.y + area.height - height)),
        width: panelWidth,
        height: height
    }
}

// The same place and width, only taller: down from a bar at the top, up from one at the bottom.
function below(bar, height, area) {
    return { x: bar.x, y: bar.y, width: bar.width, height: Math.min(height, area.y + area.height - bar.y) }
}

function above(bar, height) {
    const h = Math.min(height, bar.y + bar.height)
    return { x: bar.x, y: bar.y + bar.height - h, width: bar.width, height: h }
}

// `t` runs from 0 to 1 and may pass 1 a little (the spring).
function mix(from, to, t) {
    const at = key => from[key] + (to[key] - from[key]) * t
    return { x: at("x"), y: at("y"), width: Math.max(0, at("width")), height: Math.max(0, at("height")) }
}

if (typeof module !== "undefined") module.exports = { beside, below, above, mix }
