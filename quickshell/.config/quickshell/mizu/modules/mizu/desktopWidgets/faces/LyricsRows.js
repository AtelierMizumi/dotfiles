// Which line of a song is on, and when that changes next. `lines` are LyricsService's: { t (seconds), text, marks } sorted by
// time; an empty text is a part without singing.

// How long before its first word a line moves into place.
const LEAD = 0.35

// The line that is on at `t`: -1 before the first. Of lines that start together the later one.
function at(lines, t) {
    let low = 0, high = lines.length - 1, found = -1
    while (low <= high) {
        const mid = (low + high) >> 1
        if (lines[mid].t - LEAD <= t) { found = mid; low = mid + 1 } else high = mid - 1
    }
    return found
}

// Seconds until the next line moves in; -1: never.
function wait(lines, t) {
    const next = lines[at(lines, t) + 1]
    return next ? Math.max(0, next.t - LEAD - t) : -1
}

function gap(lines, t) {
    const i = at(lines, t)
    return lines.length > 0 && (i < 0 || lines[i].text === "")
}

// The file says when each word is sung. Without that the whole line lights: nothing is made up.
function timed(line) { return !!line && Array.isArray(line.marks) && line.marks.length > 1 }

// How much of a word is sung at `t`, and how long the rest takes.
function sung(span, t) {
    const long = span.to - span.from
    if (t >= span.to || long <= 0) return { part: t >= span.from ? 1 : 0, start: Math.max(0, span.from - t), rest: 0 }
    if (t <= span.from) return { part: 0, start: span.from - t, rest: long }
    return { part: (t - span.from) / long, start: 0, rest: span.to - t }
}

// A line that is too long is set smaller, but never under four fifths; the rest fades out at the edge.
function fit(natural, room) { return natural <= room ? 1 : Math.max(0.8, room / natural) }

if (typeof module !== "undefined") module.exports = { at, wait, gap, timed, sung, fit, LEAD }
