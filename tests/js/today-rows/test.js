// What the Today card shows: the next thing of today's calendar, then open tasks.
const assert = require("assert")
const T = require(require("../lib/locate.js")("modules/mizu/desktopWidgets/faces/TodayRows.js"))
const now = new Date(2026, 11, 24, 14, 30)
const ev = (title, time, more) => Object.assign({ id: title, title, date: "2026-12-24", time, kind: "event", done: false, color: 1, source: "local" }, more)
const task = (title, done) => ({ title, done: done === true })
const titles = rows => rows.map(r => r.title)

assert.deepStrictEqual(T.rows([], [], now, 3), [])
assert.deepStrictEqual(T.rows(undefined, undefined, now, 3), [])

// An entry has a start and no end: it counts as going on for an hour.
assert.deepStrictEqual(titles(T.rows([ev("over", "13:30"), ev("next", "16:00")], [], now, 3)), ["next"])
assert.deepStrictEqual(titles(T.rows([ev("going on", "13:31"), ev("next", "16:00")], [], now, 3)), ["going on"])
assert.deepStrictEqual(T.rows([ev("over", "09:00")], [], now, 3), [])
// Only today's, and a timed one before one that lasts all day.
assert.deepStrictEqual(T.rows([ev("tomorrow", "16:00", { date: "2026-12-25" })], [], now, 3), [])
assert.deepStrictEqual(titles(T.rows([ev("all day", ""), ev("next", "16:00")], [], now, 3)), ["next"])
assert.deepStrictEqual(titles(T.rows([ev("all day", "")], [], now, 3)), ["all day"])
// A deadline stays until it is ticked, also after its hour. Google's entries can only be read.
const due = ev("report", "09:00", { kind: "deadline" })
assert.strictEqual(T.rows([due], [], now, 3)[0].tick, true)
assert.deepStrictEqual(T.rows([Object.assign({}, due, { done: true })], [], now, 3), [])
assert.strictEqual(T.rows([Object.assign({}, due, { source: "gcal" })], [], now, 3)[0].tick, false)

// Tasks follow in their own order; `index` is the place in the whole list.
const rows = T.rows([ev("next", "16:00")], [task("a"), task("b", true), task("c"), task("d")], now, 3)
assert.deepStrictEqual(rows.map(r => [r.kind, r.title, r.index, r.time]), [["event", "next", -1, "16:00"], ["task", "a", 0, ""], ["task", "c", 2, ""]])
assert.strictEqual(T.rows([], Array.from({ length: 30 }, (_, i) => task("t" + i)), now, 3).length, 3)

// The same rows are not faded into themselves.
assert.ok(T.same(rows, T.rows([ev("next", "16:00")], [task("a"), task("b", true), task("c")], now, 3)))
assert.ok(!T.same(rows, rows.slice(1)))
console.log("today rows passed")
