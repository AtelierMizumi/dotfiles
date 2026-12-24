// Every Live2D skin that can be chosen: the one in use, then those on this computer, then the rest by name.
function list(catalog, downloaded, current, query, mineOnly) {
    const q = String(query || "").trim().toLowerCase(), out = [], seen = {}
    const has = texts => texts.some(t => t && String(t).toLowerCase().includes(q))
    const add = (id, title, second, texts) => {
        seen[id] = true
        const mine = downloaded.includes(id)
        if ((!mineOnly || mine) && (q === "" || has(texts.concat(id))))
            out.push({ id: id, title: title, second: second, mine: mine })
    }
    for (const ship of catalog || [])
        for (const s of ship.skins || [])
            add(s.prefab, ship.name, s.name, [ship.name, ship.cnName, ship.jpName, s.name, s.cnName, s.jpName])
    for (const id of downloaded)
        if (!seen[id])
            add(id, id, "", [])
    const rank = e => e.id === current ? 0 : (e.mine ? 1 : 2)
    return out.sort((a, b) => rank(a) - rank(b) || String(a.title).localeCompare(String(b.title)))
}

if (typeof module !== "undefined") module.exports = { list }
