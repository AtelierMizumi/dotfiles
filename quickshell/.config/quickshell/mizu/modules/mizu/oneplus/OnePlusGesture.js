// Where a drag on the OnePlus phone's display leads. Places: home, drawer (all apps), and two sheets pulled over them,
// control (the control centre) and notes (the notifications); power and cast (Super+P) cover it whole. Pure functions; the node tests load them.

const EDGE = 70        // px at the bottom that belong to the "go home" swipe
const TRAVEL = 420     // px of drag that open a sheet fully
const NUDGE = 60       // px a drag needs before it means anything

function isSheet(place) { return place === "control" || place === "notes" }

// While the finger is down: which sheet shows, and how far it is open (0..1).
function follow(place, startX, startY, dy, width, height) {
    if (place === "home" && dy > 0)
        return { sheet: startX > width / 2 ? "control" : "notes", pull: Math.min(1, dy / TRAVEL) }
    if (isSheet(place))
        return { sheet: place, pull: Math.max(0, Math.min(1, 1 + dy / TRAVEL)) }
    return { sheet: "", pull: 0 }
}

// The finger let go: the place to be, or "away" to put the phone down.
function release(place, startX, startY, dy, width, height) {
    if (startY > height - EDGE)
        return dy < -NUDGE ? (place === "home" ? "away" : "home") : place
    if (place === "home") {
        if (dy > TRAVEL * 0.22)
            return startX > width / 2 ? "control" : "notes"
        return dy < -NUDGE * 1.5 ? "drawer" : "home"
    }
    if (isSheet(place))
        return dy < -TRAVEL * 0.22 ? "home" : place
    return place === "drawer" && dy > NUDGE * 1.5 ? "home" : place
}

if (typeof module !== "undefined")
    module.exports = { follow, release, isSheet }
