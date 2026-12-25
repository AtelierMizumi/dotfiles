.pragma library

// Pure countdown and bounded-hover-hold math for NotificationSource popups.
// Kept pure JS so both QML (NotificationSource.qml) and Node unit tests share
// the exact same expiration and stuck-hover recovery rules. How long a popup stays
// is decided by services/NotificationPopupPolicy.js.

const UNHOLD_GRACE_MS = 1500
const MAX_HOLD_MS = 15000

// Track pointer hover on a popup: pause its clock while hovered, or release it
// with a brief grace period (only if it was actually held).
function setHold(state, key, held) {
    if (!state || !state.left || state.left[key] === undefined)
        return
    if (held) {
        if (!state.held[key])
            state.held[key] = { elapsed: 0 }
        return
    }
    if (!state.held[key])
        return
    delete state.held[key]
    state.left[key] = Math.max(state.left[key], UNHOLD_GRACE_MS)
}

// Clear all active holds without extending remaining lifetimes (used when the
// popup window hides or suppresses popups so holds cannot linger off-screen).
function releaseAllHolds(state) {
    if (!state || !state.held)
        return
    for (const key in state.held)
        delete state.held[key]
}

// Advance popup timers by intervalMs and return an array of expired keys.
// A held popup pauses until its accumulated hold reaches limit (default MAX_HOLD_MS),
// then resumes counting down so a stuck Wayland hover cannot pin it forever.
function stepTick(popups, state, intervalMs, maxHoldMs) {
    const limit = maxHoldMs === undefined ? MAX_HOLD_MS : maxHoldMs
    const expired = []
    if (!Array.isArray(popups) || !state || !state.left || !state.held)
        return expired

    for (let i = 0; i < popups.length; i++) {
        const key = popups[i].key
        const holdEntry = state.held[key]
        if (holdEntry) {
            const elapsed = (typeof holdEntry === "object" && typeof holdEntry.elapsed === "number"
                ? holdEntry.elapsed
                : (typeof holdEntry === "number" ? holdEntry : 0)) + intervalMs
            if (elapsed < limit) {
                if (typeof holdEntry === "object")
                    holdEntry.elapsed = elapsed
                else
                    state.held[key] = { elapsed: elapsed }
                continue
            }
            delete state.held[key]
        }

        const left = (state.left[key] === undefined ? 0 : state.left[key]) - intervalMs
        state.left[key] = left
        if (left <= 0)
            expired.push(key)
    }
    return expired
}
