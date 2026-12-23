// The Control Centre's tiles: which are shown, and in what order. `control.tiles` holds ids; "-id" is one the user put away.
const assert = require("assert")
const C = require(require("../lib/locate.js")("modules/mizu/oneplus/TileCatalog.js"))
const all = ["vpn", "eq", "mic", "screens", "game", "typing", "quiet", "eyes", "capture", "l2d", "waydroid", "phone"]

assert.deepStrictEqual(C.ids(), all, "the order of the design")
assert.deepStrictEqual(C.order([], all), all)
assert.deepStrictEqual(C.order(undefined, all), all)
assert.deepStrictEqual(C.order("vpn", all), all, "`ipc call options set` writes a string there")
assert.deepStrictEqual(C.order(["phone", "nonsense", "eq", "phone", 7], all), ["phone", "eq", ...all.filter(i => i !== "phone" && i !== "eq")])
assert.deepStrictEqual(C.order([], all.filter(i => i !== "waydroid")), all.filter(i => i !== "waydroid"), "its program is missing")
assert.deepStrictEqual(C.order(all.slice(0, 10), all), all, "a tile that came later joins at the end")

// put away, and back
const away = C.hide([], "game")
assert.ok(!C.order(away, all).includes("game"))
assert.deepStrictEqual(C.hidden(away, all), ["game"])
assert.deepStrictEqual(C.hidden(C.hide([], "waydroid"), all.filter(i => i !== "waydroid")), [], "a missing program is not in the tray either")
assert.deepStrictEqual(C.order(C.show(away, "game"), all), [...all.filter(i => i !== "game"), "game"], "back at the end")
assert.deepStrictEqual(C.hide(C.hide([], "game"), "game"), away, "twice is once")
assert.deepStrictEqual(C.hide([], "nonsense"), [])
assert.ok(C.isShown([], "game") && !C.isShown(away, "game") && !C.isShown([], "nonsense"))

// moved
assert.deepStrictEqual(C.order(C.move([], "phone", 0, all), all), ["phone", ...all.slice(0, 11)])
assert.deepStrictEqual(C.order(C.move([], "vpn", 11, all), all), [...all.slice(1), "vpn"])
assert.deepStrictEqual(C.order(C.move([], "vpn", 99, all), all), [...all.slice(1), "vpn"])
assert.deepStrictEqual(C.hidden(C.move(away, "vpn", 3, all), all), ["game"], "what is put away stays away")
const less = all.filter(i => i !== "waydroid")
assert.ok(C.order(C.move([], "vpn", 3, less), all).includes("waydroid"), "and a missing program's tile comes back with it")

// toggles pinned from Settings before there were tiles
assert.deepStrictEqual(C.adopt([], ["notifications", "nightlight", "keepawake", "gamemode", "bar"]), [], "all of them are there anyway")
assert.ok(C.isShown(C.adopt(["-eyes", "-quiet"], ["nightlight"]), "eyes"))
assert.ok(!C.isShown(C.adopt(["-eyes", "-quiet"], ["nightlight"]), "quiet"))
assert.strictEqual(C.tileFor("keepawake"), "game")
assert.strictEqual(C.tileFor("bar"), "", "there is no tile for the bar")
console.log("tile catalog passed")
