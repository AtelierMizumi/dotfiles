// The list of Live2D skins in Settings.
const assert = require("assert")
const { list } = require(require("../lib/locate.js")("modules/mizu/settings/Skins.js"))
const catalog = [{ name: "Takao", jpName: "高雄", skins: [{ prefab: "gaoxiong_7", name: "Beach" }, { prefab: "gaoxiong_9", name: "Dress" }] }, { name: "Anchorage", skins: [{ prefab: "ank_2", name: "Bed" }] }]
const ids = (...a) => list(catalog, ["gaoxiong_9", "own_1"], "gaoxiong_7", ...a).map(e => e.id)
assert.deepStrictEqual(ids("", false), ["gaoxiong_7", "own_1", "gaoxiong_9", "ank_2"])
assert.deepStrictEqual(ids("", true), ["own_1", "gaoxiong_9"])
assert.deepStrictEqual(ids("高雄", false), ["gaoxiong_7", "gaoxiong_9"])
assert.deepStrictEqual(ids(" BED ", false), ["ank_2"])
assert.deepStrictEqual(list(null, [], "", "", false), [])
