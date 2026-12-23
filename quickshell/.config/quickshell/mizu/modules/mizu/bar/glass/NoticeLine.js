// The queue behind the bar's one line of notifications. A notice: { key, app, title, critical }; the first one shows.

const WAITING = 2      // more than these behind the one shown are only counted

function push(queue, notice) {
    const at = queue.findIndex(e => e.key !== undefined && e.key === notice.key)
    if (at >= 0)
        return queue.map((e, i) => i === at ? notice : e)
    if (notice.critical) {
        const after = queue.findIndex(e => !e.critical)
        const i = after < 0 ? queue.length : after
        return queue.slice(0, i).concat([notice], queue.slice(i))
    }
    const last = queue[queue.length - 1]
    if (last && last.more)
        return queue.slice(0, -1).concat([{ more: last.more + 1 }])
    const plain = queue.filter(e => !e.critical)
    if (plain.length <= WAITING)
        return queue.concat([notice])
    const urgent = queue.filter(e => e.critical)
    return urgent.concat([plain[0], { more: plain.length }])
}

function next(queue) { return queue.slice(1) }
function stays(notice) { return !!notice && !!notice.critical }

function line(notice) {
    const clean = s => String(s || "").replace(/\s+/g, " ").trim()
    const app = clean(notice.app), title = clean(notice.title)
    return app === "" || app === title ? (title || app) : (title === "" ? app : app + ": " + title)
}

function holdMs(notice) {
    if (!notice)
        return 2000
    const len = notice.more ? 20 : line(notice).length
    // Base 2s, adding reading time by length, strictly capped at 4s.
    return Math.min(4000, Math.max(2000, 1500 + len * 45))
}

if (typeof module !== "undefined") module.exports = { push, next, stays, line, holdMs }
