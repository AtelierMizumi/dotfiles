// What the Today card shows. `events` are CalendarCardService's entries, `tasks` [{ title, done }].

const LASTS = 60      // an entry has a start and no end: minutes it counts as going on

function minutes(time) {
    const p = String(time).split(":")
    return Number(p[0]) * 60 + Number(p[1])
}

// The one entry of today worth showing: the first timed one that is not over, else one that lasts all day.
function next(events, now) {
    const pad = n => String(n).padStart(2, "0")
    const key = now.getFullYear() + "-" + pad(now.getMonth() + 1) + "-" + pad(now.getDate())
    const at = now.getHours() * 60 + now.getMinutes()
    const open = (events ?? []).filter(e => e.date === key && !e.done
        && (e.kind === "deadline" || e.time === "" || minutes(e.time) + LASTS > at))
    const timed = open.filter(e => e.time !== "").sort((a, b) => minutes(a.time) - minutes(b.time))
    return timed[0] ?? open[0] ?? null
}

// [{ kind: "event" | "task", title, time, index, id, color, tick }], `limit` at most.
function rows(events, tasks, now, limit) {
    const out = []
    const e = next(events, now)
    if (e)
        out.push({ kind: "event", title: e.title, time: e.time, index: -1, id: e.id, color: e.color, tick: e.kind === "deadline" && e.source !== "gcal" })
    const list = tasks ?? []
    for (let i = 0; i < list.length && out.length < limit; i++)
        if (!list[i].done)
            out.push({ kind: "task", title: list[i].title, time: "", index: i, id: "", color: 0, tick: true })
    return out
}

function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }

if (typeof module !== "undefined") module.exports = { next, rows, same }
