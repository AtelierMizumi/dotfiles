// Settings as data: every option has one row or a reason, every row leads somewhere, and search finds rows in both languages.
const assert = require("assert")
const fs = require("fs")
const path = require("path")
const locate = require("../lib/locate.js")
const file = locate("modules/mizu/settings/Catalog.js")
const C = require(file)
const here = path.dirname(file), shell = path.resolve(here, "../../..")
const service = fs.readFileSync(path.join(shell, "services/SettingsService.qml"), "utf8")
const links = fs.readFileSync(path.join(here, "SettingsLinks.qml"), "utf8")

const defaults = {}
for (const m of service.split("readonly property var defaults: ({")[1].split("\n    })")[0].matchAll(/^\s+"([\w.]+)":\s*(.+?),?\s*(?:\/\/.*)?$/gm)) defaults[m[1]] = JSON.parse(m[2])
assert.ok(Object.keys(defaults).length > 60)

const rows = C.PAGES.flatMap(p => p.sections.flatMap(s => s.rows))
const type = { switch: "boolean", range: "number", text: "string", choice: "string" }
const seen = {}
for (const row of rows) {
    const name = row.k || row.l || row.name
    assert.ok(row.t && row.t.length === 2 && row.t.every(x => x), name + " has both languages")
    for (const key of row.keeps || []) { assert.ok(key in defaults, key); seen[key] = true }
    if (row.d) assert.strictEqual(row.d.length, 2, name)
    if (row.k) {
        assert.ok(row.k in defaults, row.k + " is an option")
        assert.strictEqual(typeof defaults[row.k], type[row.kind], row.k)
        assert.ok(!(row.k in seen), row.k + " is there twice")
        seen[row.k] = true
        if (row.o) assert.ok(row.o.some(o => o[0] === defaults[row.k]), row.k + " offers its default")
        if (row.r) assert.ok(defaults[row.k] >= row.r[0] && defaults[row.k] <= row.r[1], row.k)
    } else if (row.l) {
        assert.ok(new RegExp("^        " + row.l + ": \\{", "m").test(links), row.l + " is in SettingsLinks.qml")
    } else {
        assert.ok(fs.existsSync(path.join(here, row.name + ".qml")), row.name)
    }
}
// What a link keeps says so with a line `// keeps: key, key`.
for (const m of links.matchAll(/\/\/ keeps: (.+)$/gm)) for (const key of m[1].split(/,\s*/)) { assert.ok(key in defaults, key); assert.ok(!(key in seen), key + " twice"); seen[key] = true }
for (const m of links.matchAll(/^        (\w+): \{/gm)) assert.ok(rows.some(r => r.l === m[1]), "the link " + m[1] + " has a row")
for (const key in C.ELSEWHERE) { assert.ok(key in defaults, key); assert.ok(!(key in seen), key + " has a row and an excuse") }
assert.deepStrictEqual(Object.keys(defaults).filter(k => !(k in seen) && !(k in C.ELSEWHERE)), [], "options nobody can reach")

for (const old of ["quick", "appearance", "desktop", "general", "niri", "about", "l2d", "live2d", "display", "bar"]) assert.ok(C.at(old) >= 0, old)
assert.strictEqual(C.at("nonsense"), -1)

const titles = q => C.find(q).map(h => h.it.t[0])
assert.strictEqual(titles("do nhun")[0], "Bounce")
assert.strictEqual(titles("Độ nhún")[0], "Bounce")
assert.ok(titles("bounce").includes("Bounce"))
assert.ok(titles("dia nhac").length > 0, "a widget by its name")
assert.ok(titles("khoa").includes("Lock now"))
assert.deepStrictEqual(C.find("  "), [])
assert.deepStrictEqual(C.find("zzzz"), [])
