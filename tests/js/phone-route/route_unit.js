// Unit tests for PhoneRoute.js (modules/mizu/quickPanel/PhoneRoute.js).
// Run: node route_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

const src = fs.readFileSync(locate("modules/mizu/quickPanel/PhoneRoute.js"), "utf8").replace(".pragma library", "")
const PR = {}
new Function("PR", src + ";PR.QUICK=QUICK;PR.APPS=APPS;PR.SETTINGS=SETTINGS;PR.WALLPAPERS=WALLPAPERS;PR.ALL=ALL;PR.isScreen=isScreen;PR.open=open;PR.top=top;PR.floor=floor;PR.go=go;PR.back=back;PR.home=home;PR.byNumber=byNumber;PR.startsSearch=startsSearch;")(PR)

// open()
assert.deepStrictEqual(PR.open("quick"), { stack: ["quick"] })
assert.deepStrictEqual(PR.open("apps"), { stack: ["apps"] })
assert.deepStrictEqual(PR.open("unknown"), { stack: ["quick"] }, "unknown entry falls back to quick")
assert.deepStrictEqual(PR.open(""), { stack: ["quick"] })

// top() and floor()
let s = PR.open("apps")
assert.strictEqual(PR.top(s), "apps")
assert.strictEqual(PR.floor(s), "apps")
assert.strictEqual(PR.top({ stack: [] }), "quick")
assert.strictEqual(PR.floor({ stack: [] }), "quick")

// go(): pushes new screens, ignores unknown/same-top, pops back to existing lower entry
s = PR.open("quick")
const sApps = PR.go(s, "apps")
assert.deepStrictEqual(sApps, { stack: ["quick", "apps"] })
assert.deepStrictEqual(s, { stack: ["quick"] }, "go must not mutate input state")
assert.strictEqual(PR.go(sApps, "apps"), sApps, "go to current top is a no-op")
assert.strictEqual(PR.go(sApps, "bogus"), sApps, "unknown screen ignored")

const sSet = PR.go(sApps, "settings")
assert.deepStrictEqual(sSet, { stack: ["quick", "apps", "settings"] })
assert.strictEqual(PR.top(sSet), "settings")
assert.strictEqual(PR.floor(sSet), "quick")

const sPopped = PR.go(sSet, "apps")
assert.deepStrictEqual(sPopped, { stack: ["quick", "apps"] }, "go to existing lower screen pops back to it")

// back(): returns { state, closed }
const b1 = PR.back(sSet)
assert.strictEqual(b1.closed, false)
assert.deepStrictEqual(b1.state, { stack: ["quick", "apps"] })

const b2 = PR.back(b1.state)
assert.strictEqual(b2.closed, false)
assert.deepStrictEqual(b2.state, { stack: ["quick"] })

const b3 = PR.back(b2.state)
assert.strictEqual(b3.closed, true)
assert.deepStrictEqual(b3.state, { stack: ["quick"] })

// home()
assert.deepStrictEqual(PR.home(sSet), { stack: ["quick"] })

// byNumber(1..5)
assert.strictEqual(PR.byNumber(1), "quick")
assert.strictEqual(PR.byNumber(2), "apps")
assert.strictEqual(PR.byNumber(3), "wallpapers")
assert.strictEqual(PR.byNumber(4), "settings")
assert.strictEqual(PR.byNumber(0), "")
assert.strictEqual(PR.byNumber(5), "")

// startsSearch(text, ctrl, alt, meta)
assert.strictEqual(PR.startsSearch("a", false, false, false), true)
assert.strictEqual(PR.startsSearch("1", false, false, false), true)
assert.strictEqual(PR.startsSearch("/", false, false, false), true)
assert.strictEqual(PR.startsSearch(" ", false, false, false), false, "space does not start search")
assert.strictEqual(PR.startsSearch("", false, false, false), false)
assert.strictEqual(PR.startsSearch("ab", false, false, false), false)
assert.strictEqual(PR.startsSearch("\x7f", false, false, false), false)
assert.strictEqual(PR.startsSearch("a", true, false, false), false, "ctrl+key is shortcut")
assert.strictEqual(PR.startsSearch("a", false, true, false), false, "alt+key is shortcut")
assert.strictEqual(PR.startsSearch("a", false, false, true), false, "meta+key is shortcut")

console.log("route_unit ok")
