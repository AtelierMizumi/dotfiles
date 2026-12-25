// EventMath source tracking & merging for read-only Google Calendar sync.
const assert = require("assert")
const fs = require("fs")
const vm = require("vm")
const path = require("../lib/locate.js")("modules/common/functions/EventMath.js")
const code = fs.readFileSync(path, "utf8").replace(/^\.pragma library\s*/m, "")
const E = {}
vm.runInNewContext(code, E, { filename: path })

// Default source is "local" for backwards compatibility.
const local = E.clean({ title: "Local note", date: "2026-12-24", time: "09:00" })
assert.strictEqual(local.source, "local")

// Google Calendar events preserve source: "gcal".
const gcal = E.clean({ id: "gcal:0:abc:2026-12-24", title: "Team Sync", date: "2026-12-24", time: "10:00", source: "gcal" })
assert.strictEqual(gcal.source, "gcal")

// Unknown source values fall back safely to "local".
const other = E.clean({ title: "Fallback", date: "2026-12-24", source: "unknown" })
assert.strictEqual(other.source, "local")

// mergeSources combines local + gcal, deduplicates by id, and keeps sorted order.
const merged = E.mergeSources(
    [{ id: "e1", title: "B local", date: "2026-12-25", time: "08:00", note: "", color: 0, kind: "event", done: false, source: "local" }],
    [
        { id: "gcal:0:1:2026-12-24", title: "A gcal", date: "2026-12-24", time: "", note: "", color: 1, kind: "event", done: false, source: "gcal" },
        { id: "gcal:0:1:2026-12-24", title: "A gcal dup", date: "2026-12-24", time: "", note: "", color: 1, kind: "event", done: false, source: "gcal" }
    ]
)
assert.strictEqual(merged.length, 2)
assert.strictEqual(merged[0].id, "gcal:0:1:2026-12-24")
assert.strictEqual(merged[0].source, "gcal")
assert.strictEqual(merged[1].id, "e1")
assert.strictEqual(merged[1].source, "local")

console.log("event source passed")
