// Unit tests for NotificationGrouping.js (modules/mizu/quickPanel/NotificationGrouping.js).
// Run: node grouping_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

const src = fs.readFileSync(locate("modules/mizu/quickPanel/NotificationGrouping.js"), "utf8").replace(".pragma library", "")
const NG = {}
new Function("NG", src + ";NG.groupIdOf=groupIdOf;NG.groupsOf=groupsOf;NG.groupItems=groupItems;NG.groupKeys=groupKeys;NG.cardData=cardData;NG.pruneExpandedGroups=pruneExpandedGroups;NG.ago=ago;")(NG)

// groupIdOf
assert.strictEqual(NG.groupIdOf({ app: "Discord", key: "1" }), "Discord")
assert.strictEqual(NG.groupIdOf({ app: "", key: "42" }), "#42")

const list = [
    { index: 99, key: "k1", app: "Discord", title: "Alice", body: "hi", time: 1000, urgency: 1, icon: "discord" },
    { index: 98, key: "k2", app: "", title: "Sys", body: "ok", time: 900, urgency: 0, icon: "info" },
    { index: 97, key: "k3", app: "Discord", title: "Bob", body: "yo", time: 800, urgency: 2, icon: "discord" }
]

// groupsOf: newest-group-first order, aggregates count & max urgency, keeps newest n
const groups = NG.groupsOf(list)
assert.strictEqual(groups.length, 2)
assert.strictEqual(groups[0].gid, "Discord")
assert.strictEqual(groups[0].count, 2)
assert.strictEqual(groups[0].urgency, 2)
assert.strictEqual(groups[0].n.key, "k1")
assert.strictEqual(groups[1].gid, "#k2")
assert.strictEqual(groups[1].count, 1)

// groupItems & groupKeys
const dItems = NG.groupItems(list, "Discord")
assert.strictEqual(dItems.length, 2)
assert.deepStrictEqual(NG.groupKeys(list, "Discord"), ["k1", "k3"])
assert.deepStrictEqual(NG.groupKeys(list, "Missing"), [])

// cardData: omits raw `index`, outputs exact expected keys
const cd = NG.cardData(groups[0])
assert.deepStrictEqual(Object.keys(cd).sort(), ["app", "body", "gid", "groupCount", "icon", "key", "time", "title", "urgency"])
assert.strictEqual("index" in cd, false)
assert.strictEqual(cd.groupCount, 2)
assert.strictEqual(cd.urgency, 2)

// pruneExpandedGroups: drops <=1, preserves >1, does not mutate input
const exp = { Discord: true, Slack: true, "#k2": true }
const pruned = NG.pruneExpandedGroups(exp, { Discord: 2, Slack: 1 })
assert.deepStrictEqual(pruned.next, { Discord: true })
assert.strictEqual(pruned.changed, true)
assert.deepStrictEqual(exp, { Discord: true, Slack: true, "#k2": true }, "input must not be mutated")
const unchanged = NG.pruneExpandedGroups({ Discord: true }, { Discord: 3 })
assert.strictEqual(unchanged.changed, false)
assert.deepStrictEqual(unchanged.next, { Discord: true })

// ago
const now = 1000 * 86400 * 10
assert.strictEqual(NG.ago(now, now + 5000), "now", "negative delta clamps to now")
assert.strictEqual(NG.ago(now, now - 59000), "now")
assert.strictEqual(NG.ago(now, now - 60000), "1m")
assert.strictEqual(NG.ago(now, now - 3599000), "59m")
assert.strictEqual(NG.ago(now, now - 3600000), "1h")
assert.strictEqual(NG.ago(now, now - 86399000), "23h")
assert.strictEqual(NG.ago(now, now - 86400000), "1d")

console.log("grouping_unit ok")
