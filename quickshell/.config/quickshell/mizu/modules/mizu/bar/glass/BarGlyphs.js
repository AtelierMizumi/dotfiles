// Which Material Symbol stands for a state in the bar.

function battery(percent, charging) {
    if (charging)
        return "battery_charging_full"
    const p = Number(percent)
    if (!(p > 10))
        return "battery_alert"
    return p >= 95 ? "battery_full" : "battery_" + Math.max(1, Math.min(6, Math.round(p / 100 * 7))) + "_bar"
}

if (typeof module !== "undefined") module.exports = { battery }
