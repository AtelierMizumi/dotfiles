// What the weather card says. `hourly` is WeatherSource's: up to eight readings three hours apart, the first one for now,
// each { label: "21:00", iconName, condition: "Light rain", temp: "23°", rain: 75 }.

const WET = /rain|drizzle|shower|thunder/i

function wet(entry) { return WET.test(String(entry.condition || "")) || Number(entry.rain) >= 60 }

function next(hourly, count, vietnamese) {
    return (Array.isArray(hourly) ? hourly : []).slice(0, count).map((e, i) => ({
        hour: i === 0 ? (vietnamese ? "Giờ này" : "Now") : e.label,
        icon: e.iconName || "cloud",
        temp: e.temp || ""
    }))
}

// The one thing worth knowing for the next twelve hours: when the rain comes, or when it stops. "" when it stays dry.
function advice(hourly, vietnamese) {
    const near = (Array.isArray(hourly) ? hourly : []).slice(0, 5)
    if (near.length === 0)
        return ""
    const now = wet(near[0]), change = near.find(e => wet(e) !== now)
    if (!change)
        return now ? (vietnamese ? "Mưa suốt 12 giờ tới" : "Rain for the next 12 hours") : ""
    if (now)
        return (vietnamese ? "Tạnh khoảng " : "Dry from about ") + change.label
    return (vietnamese ? "Mưa từ khoảng " : "Rain from about ") + change.label
}

// Only the sky itself has a colour.
function sunny(icon) { return /sunny|clear_day|partly_cloudy_day/.test(String(icon)) }

if (typeof module !== "undefined") module.exports = { next, advice, sunny }
