// How things give under the hand and spring back (settings "motion.bounce"). Only controls and dragged things use it;
// panels get `panel`, a much smaller spring, because a large box that wobbles is unpleasant.

// panel, bounce: OutBack overshoots. squash: how much a pressed control shrinks. rubber: how much is left of a pull past
// the end (0 = it stops dead).
const LEVELS = {
    calm: { panel: 0.87, bounce: 0.87, squash: 0.05, rubber: 0 },
    medium: { panel: 1.15, bounce: 1.7, squash: 0.08, rubber: 0.35 },
    strong: { panel: 1.4, bounce: 2.8, squash: 0.12, rubber: 0.55 }
}
const STILL = { panel: 0, bounce: 0, squash: 0, rubber: 0 }

function level(name, reduced) {
    return reduced ? STILL : (LEVELS[name] || LEVELS.medium)
}

// How far something gives when pulled `over` px past its end. It never gives more than `limit`.
function rubber(over, limit, share) {
    const far = Math.abs(over) * share
    return far === 0 || limit <= 0 ? 0 : Math.sign(over) * limit * far / (limit + far)
}

// Where a thing dragged to `at` is drawn when it belongs between `low` and `high`.
function pull(at, low, high, limit, share) {
    const inside = Math.max(low, Math.min(high, at))
    return inside + rubber(at - inside, limit, share)
}

if (typeof module !== "undefined") module.exports = { LEVELS, level, rubber, pull }
