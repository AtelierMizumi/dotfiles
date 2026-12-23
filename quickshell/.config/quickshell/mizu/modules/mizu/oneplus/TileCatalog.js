// The Control Centre's tiles. What each one does is in OnePlusControl.qml; which are shown, and where, is worked out here
// from `control.tiles` in the settings: ids in the user's order, "-id" for one that was put away. Ids missing there are new
// and join at the end.

const TILES = [
    { id: "vpn", icon: "vpn_key", en: "DNS / VPN", vi: "DNS / VPN" },
    { id: "eq", icon: "headphones", en: "Headphones", vi: "Tai nghe" },
    { id: "mic", icon: "mic", en: "Mic", vi: "Micro" },
    { id: "screens", icon: "desktop_windows", en: "Displays", vi: "Màn hình" },
    { id: "game", icon: "sports_esports", en: "Game", vi: "Chơi game" },
    { id: "typing", icon: "keyboard", en: "Typing", vi: "Bộ gõ" },
    { id: "quiet", icon: "do_not_disturb_on", en: "Quiet", vi: "Yên lặng" },
    { id: "eyes", icon: "dark_mode", en: "Eyes", vi: "Dịu mắt" },
    { id: "capture", icon: "screenshot_region", en: "Capture", vi: "Chụp" },
    { id: "l2d", icon: "person", en: "Live2D", vi: "Live2D" },
    { id: "waydroid", icon: "android", en: "Waydroid", vi: "Waydroid" },
    { id: "phone", icon: "smartphone", en: "OnePlus 13", vi: "OnePlus 13" }
]
// What Settings calls them on its "pin" entries.
const PINS = { notifications: "quiet", nightlight: "eyes", gamemode: "game", keepawake: "game" }

function ids() { return TILES.map(t => t.id) }
function tile(id) { return TILES.find(t => t.id === id) ?? null }
function tileFor(pin) { return PINS[pin] ?? "" }

// The saved list, tidied: known ids, each once.
function clean(saved) {
    const seen = {}
    return (Array.isArray(saved) ? saved : []).filter(entry => {
        const id = String(entry).replace(/^-/, "")
        return tile(id) !== null && !seen[id] && (seen[id] = true)
    })
}
function full(saved) {
    const list = clean(saved)
    return list.concat(ids().filter(id => !list.includes(id) && !list.includes("-" + id)))
}
function shorten(list) { return list.join() === ids().join() ? [] : list }

function order(saved, available) { return full(saved).filter(id => available.includes(id)) }
function hidden(saved, available) { return clean(saved).filter(e => e.startsWith("-")).map(e => e.slice(1)).filter(id => available.includes(id)) }
function isShown(saved, id) { return full(saved).includes(id) }

function without(saved, id) { return full(saved).filter(e => e !== id && e !== "-" + id) }
function hide(saved, id) { return tile(id) ? shorten(without(saved, id).concat("-" + id)) : clean(saved) }
function show(saved, id) { return tile(id) && !isShown(saved, id) ? shorten(without(saved, id).concat(id)) : clean(saved) }

// `id` to the place `to` among the tiles on screen.
function move(saved, id, to, available) {
    const list = without(saved, id), onScreen = list.filter(e => available.includes(e))
    const before = onScreen[Math.max(0, to)]
    list.splice(before === undefined ? list.length : list.indexOf(before), 0, id)
    return shorten(list)
}

function adopt(saved, pinned) {
    return (Array.isArray(pinned) ? pinned : []).map(tileFor).filter(id => id !== "").reduce((list, id) => show(list, id), clean(saved))
}

if (typeof module !== "undefined") module.exports = { TILES, ids, tile, tileFor, order, hidden, isShown, hide, show, move, adopt }
