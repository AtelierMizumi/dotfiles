// The sun's way across the day (SkyFace.qml) and the picture of the day (PhotoFace.qml).

// "06:08 AM" (WeatherSource) as minutes since midnight, -1 when unknown.
function minutes(text) {
    const m = /^(\d{1,2}):(\d{2}) ([AP])M$/.exec(String(text || ""))
    return m ? (Number(m[1]) % 12 + (m[3] === "P" ? 12 : 0)) * 60 + Number(m[2]) : -1
}

// `share`: how much of the arc is behind the sun. At night it is the whole of it, or none after midnight.
function sun(now, rise, set) {
    if (rise < 0 || set <= rise)
        return null
    if (now < rise)
        return { up: false, share: 0, next: "rise", left: rise - now }
    if (now >= set)
        return { up: false, share: 1, next: "rise", left: 1440 - now + rise }
    return { up: true, share: (now - rise) / (set - rise), next: "set", left: set - now }
}

function span(minutesLeft, vi) {
    const h = Math.floor(minutesLeft / 60), m = minutesLeft % 60
    if (h === 0)
        return m + (vi ? " phút" : " min")
    return h + (vi ? " giờ" : " h") + (m > 0 ? " " + m : "")
}

// The first `t` of the curve [x0, y0, cx, cy, x1, y1]: its control point and its end.
function upTo(c, t) {
    const mix = (a, b) => a + (b - a) * t
    const cx = mix(c[0], c[2]), cy = mix(c[1], c[3])
    return { cx: cx, cy: cy, x: mix(cx, mix(c[2], c[4])), y: mix(cy, mix(c[3], c[5])) }
}

function day(date) { return Math.round(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000) }
function pick(count, today, skipped) { return count > 0 ? (today + skipped) % count : -1 }

if (typeof module !== "undefined") module.exports = { minutes, sun, span, upTo, day, pick }
