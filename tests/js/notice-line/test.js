// The one line in the bar: notices wait their turn, a flood becomes a number, a critical one stays.
const assert = require("assert")
const N = require(require("../lib/locate.js")("modules/mizu/bar/glass/NoticeLine.js"))
const n = (key, critical) => ({ key, app: "App", title: "T" + key, critical: !!critical })

let q = N.push([], n(1))
assert.deepStrictEqual(q.map(e => e.key), [1])
q = N.push(N.push(q, n(2)), n(3))
assert.deepStrictEqual(q.map(e => e.key), [1, 2, 3])
// The same one again (an app updating its notice) replaces its line, in place.
q = N.push(q, Object.assign(n(2), { title: "new" }))
assert.deepStrictEqual(q.map(e => e.title), ["T1", "new", "T3"])
// More than three: what waits is folded into one line that only counts.
q = N.push(N.push(q, n(4)), n(5))
assert.strictEqual(q.length, 2)
assert.strictEqual(q[0].key, 1)
assert.strictEqual(q[1].more, 4)
// A critical one goes first and is never folded.
q = N.push(q, n(6, true))
assert.strictEqual(q[0].key, 6)
assert.strictEqual(N.stays(q[0]), true)
assert.strictEqual(N.stays(n(1)), false)
assert.deepStrictEqual(N.next(q).map(e => e.key || "more"), [1, "more"])
assert.deepStrictEqual(N.next([]), [])

// News is only what is later than everything seen: not the history, and not the older one left after a dismissal.
const at = seq => ({ key: "k" + seq, seq })
assert.strictEqual(N.news([at(3), at(2)], -1), null)
assert.strictEqual(N.latest([at(2), at(3)]), 3)
assert.strictEqual(N.latest([]), 0)
assert.strictEqual(N.news([at(1)], 0).seq, 1)          // the very first one ever
assert.strictEqual(N.news([at(4), at(3)], 3).seq, 4)
assert.strictEqual(N.news([at(2)], 3), null)
assert.strictEqual(N.news([], 0), null)

assert.strictEqual(N.line(n(7)), "App: T7")
assert.strictEqual(N.line({ app: "", title: "only" }), "only")
assert.strictEqual(N.line({ app: "Mail", title: "Mail" }), "Mail")
assert.strictEqual(N.line({ app: "A", title: "two\nlines\t here " }), "A: two lines here")
assert.strictEqual(N.holdMs(null), 2000)
assert.strictEqual(N.holdMs({ app: "A", title: "Hi" }), 2000)
assert.ok(N.holdMs({ app: "Mail", title: "You have a new message today" }) > 2500)
assert.strictEqual(N.holdMs({ app: "Mail", title: "x".repeat(120) }), 4000)
console.log("notice line passed")
