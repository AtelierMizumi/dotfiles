.pragma library

// Pure notification grouping and formatting helpers for QuickPanelNotifications.

function groupIdOf(n) {
    return n.app !== "" ? n.app : "#" + n.key
}

function groupItems(list, gid) {
    return list.filter(n => groupIdOf(n) === gid)
}

function groupKeys(list, gid) {
    return groupItems(list, gid).map(n => n.key)
}

// -> [{ gid, count, urgency, n }] newest group first; `n` is the group's
// newest notification and `urgency` the most urgent one inside it.
function groupsOf(list) {
    const order = []
    const map = Object.create(null)
    for (let i = 0; i < list.length; i++) {
        const gid = groupIdOf(list[i])
        if (!(gid in map)) {
            map[gid] = { gid: gid, count: 0, urgency: 0, n: list[i] }
            order.push(gid)
        }
        map[gid].count++
        map[gid].urgency = Math.max(map[gid].urgency, list[i].urgency)
    }
    return order.map(gid => map[gid])
}

// Only the fields the cards use (omits raw `index` field).
function cardData(g) {
    return {
        gid: g.gid,
        key: g.n.key,
        app: g.n.app,
        title: g.n.title,
        body: g.n.body,
        time: g.n.time,
        urgency: g.urgency,
        icon: g.n.icon,
        groupCount: g.count
    }
}

// Drops expanded groups that shrank back to <= 1 or disappeared without mutating `expanded`.
function pruneExpandedGroups(expanded, wantCounts) {
    let changed = false
    for (const gid in expanded) {
        if (!(wantCounts[gid] > 1)) {
            changed = true
            break
        }
    }
    if (!changed)
        return { changed: false, next: expanded }
    const next = {}
    for (const gid in expanded) {
        if (wantCounts[gid] > 1)
            next[gid] = true
    }
    return { changed: true, next: next }
}

// "now", "5m", "3h", "2d"
function ago(nowMs, ms) {
    const s = Math.max(0, Math.floor((nowMs - ms) / 1000))
    if (s < 60)
        return "now"
    if (s < 3600)
        return Math.floor(s / 60) + "m"
    if (s < 86400)
        return Math.floor(s / 3600) + "h"
    return Math.floor(s / 86400) + "d"
}
