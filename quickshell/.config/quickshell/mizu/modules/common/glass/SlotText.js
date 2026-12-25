// Values for a Slot (Slot.qml): each has a widest form, so the box around it never has to change.
// widest: percent "100%", rate "99,9" with its unit "MB/s", count "9+".

function number(value) {
    const n = Number(value)
    return isFinite(n) && n > 0 ? n : 0
}

// Two or three digits, one decimal below ten times ten: at most four characters.
function short(n, decimalComma) {
    const text = n >= 99.95 ? String(Math.round(n)) : n.toFixed(1)
    return decimalComma ? text.replace(".", ",") : text
}

function rate(bytesPerSecond, decimalComma) {
    const kb = number(bytesPerSecond) / 1024
    if (kb < 999.5)
        return { value: String(Math.round(kb)), unit: "KB/s" }
    const mb = kb / 1024
    if (mb < 999.5)
        return { value: short(mb, decimalComma), unit: "MB/s" }
    return { value: short(mb / 1024, decimalComma), unit: "GB/s" }
}

function percent(value) {
    return Math.min(100, Math.round(number(value))) + "%"
}

function count(n) {
    return n <= 0 ? "" : (n > 9 ? "9+" : String(n))
}

function bytes(bytesCount, decimalComma) {
    const mb = number(bytesCount) / (1024 * 1024)
    if (mb === 0)
        return { value: "0", unit: "MB" }
    if (mb < 999.5)
        return { value: String(Math.max(1, Math.round(mb))), unit: "MB" }
    return { value: short(mb / 1024, decimalComma), unit: "GB" }
}

if (typeof module !== "undefined") module.exports = { rate, percent, count, bytes }
