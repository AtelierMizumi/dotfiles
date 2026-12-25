// Unit tests for NotificationPopupTimer.js (modules/common/functions/NotificationPopupTimer.js).
// Run: node popup_timer_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

function loadTimerLib() {
    const src = fs.readFileSync(locate("modules/common/functions/NotificationPopupTimer.js"), "utf8")
        .replace(".pragma library", "")
    const PT = {}
    new Function(
        "PT",
        src + ";PT.UNHOLD_GRACE_MS=UNHOLD_GRACE_MS;PT.MAX_HOLD_MS=MAX_HOLD_MS;PT.setHold=setHold;PT.releaseAllHolds=releaseAllHolds;PT.stepTick=stepTick;"
    )(PT)
    return PT
}

const PT = loadTimerLib()

// ===== constants =====
assert.strictEqual(PT.UNHOLD_GRACE_MS, 1500)
assert.strictEqual(PT.MAX_HOLD_MS, 15000)

// ===== stepTick normal countdown =====
{
    const popups = [{ key: "k1" }, { key: "k2" }]
    const state = { left: { k1: 400, k2: 600 }, held: {} }

    assert.deepStrictEqual(PT.stepTick(popups, state, 200), [])
    assert.strictEqual(state.left.k1, 200)
    assert.strictEqual(state.left.k2, 400)

    assert.deepStrictEqual(PT.stepTick(popups, state, 200), ["k1"])
    assert.strictEqual(state.left.k1, 0)
    assert.strictEqual(state.left.k2, 200)
}

// ===== setHold pauses countdown & unhold grants grace only when actually held =====
{
    const popups = [{ key: "k1" }]
    const state = { left: { k1: 400 }, held: {} }

    // Unholding an unheld card must NOT extend left back to UNHOLD_GRACE_MS.
    PT.setHold(state, "k1", false)
    assert.strictEqual(state.left.k1, 400, "redundant unhold must not extend countdown")

    PT.setHold(state, "k1", true)
    assert.ok(Boolean(state.held.k1), "k1 marked held")
    assert.deepStrictEqual(PT.stepTick(popups, state, 200), [])
    assert.strictEqual(state.left.k1, 400, "held card does not decrement")

    PT.setHold(state, "k1", false)
    assert.strictEqual(state.held.k1, undefined, "hold cleared")
    assert.strictEqual(state.left.k1, 1500, "unholding short remaining card grants UNHOLD_GRACE_MS")

    // When remaining time exceeds UNHOLD_GRACE_MS, keep the larger remaining time.
    state.left.k1 = 3000
    PT.setHold(state, "k1", true)
    PT.setHold(state, "k1", false)
    assert.strictEqual(state.left.k1, 3000)
}

// ===== bounded hover hold (prevents stuck Wayland hover from freezing popup forever) =====
{
    const popups = [{ key: "stuck" }]
    const state = { left: { stuck: 400 }, held: {} }
    PT.setHold(state, "stuck", true)

    // For just under MAX_HOLD_MS (15000ms = 75 ticks of 200ms), card stays paused.
    for (let i = 0; i < 74; i++) {
        assert.deepStrictEqual(PT.stepTick(popups, state, 200), [])
        assert.strictEqual(state.left.stuck, 400, "still paused before MAX_HOLD_MS")
    }

    // Re-calling setHold(true) while already held must not reset elapsed hold timer.
    PT.setHold(state, "stuck", true)

    // Tick reaching MAX_HOLD_MS (15000ms) releases hold and starts/continues countdown.
    assert.deepStrictEqual(PT.stepTick(popups, state, 200), [])
    assert.strictEqual(state.held.stuck, undefined, "stuck hold automatically cleared at MAX_HOLD_MS")
    assert.strictEqual(state.left.stuck, 200, "countdown resumes cleanly after MAX_HOLD_MS")

    assert.deepStrictEqual(PT.stepTick(popups, state, 200), ["stuck"], "stuck popup expires")
}

// ===== releaseAllHolds =====
{
    const state = {
        left: { a: 300, b: 2500 },
        held: { a: { elapsed: 1000 }, b: { elapsed: 2000 } }
    }
    PT.releaseAllHolds(state)
    assert.deepStrictEqual(state.held, {}, "all holds cleared")
    assert.strictEqual(state.left.a, 300, "releaseAllHolds does not extend left")
    assert.strictEqual(state.left.b, 2500)
}

console.log("OK: popup_timer_unit")
