// Forecast row slicing and rain advice for WeatherFace (Track C, Task 1).

function pad2(n) {
    return (n < 10 ? "0" : "") + String(n)
}

function parseEntryTime(entry) {
    if (!entry)
        return NaN
    if (entry.time !== undefined) {
        var t = Date.parse(entry.time)
        if (!isNaN(t))
            return t
    }
    return NaN
}

function isRainy(entry) {
    if (!entry)
        return false
    if (typeof entry.rain === "number" && entry.rain >= 50)
        return true
    if (typeof entry.precipChance === "number" && entry.precipChance >= 50)
        return true
    var icon = String(entry.iconName || entry.icon || "")
    return icon.indexOf("rain") >= 0 || icon.indexOf("storm") >= 0 || icon.indexOf("shower") >= 0
}

function parseHour(entry, ts) {
    if (!isNaN(ts))
        return new Date(ts).getHours()
    if (typeof entry.hour === "number")
        return entry.hour
    if (entry.label !== undefined) {
        var m = String(entry.label).match(/(\d{1,2})/)
        if (m)
            return parseInt(m[1], 10)
    }
    return parseInt(entry.hour, 10) || 0
}

function parseTemp(entry) {
    var raw = entry.temp !== undefined ? entry.temp : entry.temperature
    if (raw === undefined || raw === null || raw === "")
        return ""
    var n = parseFloat(String(raw).replace("°", "").trim())
    return isNaN(n) ? "" : Math.round(n)
}

function next(hourly, now, count) {
    if (!Array.isArray(hourly) || hourly.length === 0)
        return []
    var ref = now instanceof Date ? now : new Date(now || Date.now())
    var limit = count > 0 ? count : 6
    var nextHour = new Date(ref.getFullYear(), ref.getMonth(), ref.getDate(), ref.getHours() + 1, 0, 0, 0).getTime()
    var out = []
    for (var i = 0; i < hourly.length && out.length < limit; i++) {
        var e = hourly[i]
        var ts = parseEntryTime(e)
        if (!isNaN(ts) && ts < nextHour)
            continue
        out.push({
            hour: pad2(parseHour(e, ts)),
            icon: String(e.iconName || e.icon || "cloud"),
            temp: parseTemp(e)
        })
    }
    return out
}

function advice(hourly, now, language) {
    if (!Array.isArray(hourly) || hourly.length === 0)
        return ""
    var ref = now instanceof Date ? now : new Date(now || Date.now())
    var nextHour = new Date(ref.getFullYear(), ref.getMonth(), ref.getDate(), ref.getHours() + 1, 0, 0, 0).getTime()
    var horizon = nextHour + 12 * 3600 * 1000
    for (var i = 0; i < hourly.length; i++) {
        var e = hourly[i]
        var ts = parseEntryTime(e)
        if (!isNaN(ts) && (ts < nextHour || ts >= horizon))
            continue
        if (isRainy(e)) {
            var hh = pad2(parseHour(e, ts))
            return language === "en" ? ("Rain from " + hh + ":00") : ("Mưa từ " + hh + " giờ")
        }
    }
    return ""
}

if (typeof module !== "undefined")
    module.exports = { next, advice }
