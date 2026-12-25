// What the tools behind the Control Centre's tiles print, as plain values. Pure functions, tested with captured output in
// tests/js/toggle-parse. Anything unreadable means "missing" or empty, never an exception: the tile then hides itself.

function plain(text) { return String(text ?? "").replace(/\x1b\[[0-9;]*m/g, "") }

function json(text) {
    try {
        const value = JSON.parse(text)
        return value && typeof value === "object" && !Array.isArray(value) ? value : null
    } catch (e) {
        return null
    }
}

// ===== VPN =====

// "on" | "off" | "terms" (the owner must accept Cloudflare's terms once, in a terminal; the shell never does) | "missing"
function warp(text) {
    const t = plain(text)
    if (/accept the WARP Terms/i.test(t))
        return "terms"
    const m = /^\s*Status update:\s*(\w+)/im.exec(t)
    return !m ? "missing" : /^connect(ed|ing)$/i.test(m[1]) ? "on" : "off"
}

function tailscale(text) {
    const d = json(text)
    const state = { Running: "on", Starting: "on", Stopped: "off", NoState: "off", NeedsLogin: "login", NeedsMachineAuth: "login" }[d?.BackendState]
    return state ? { state: state, name: String(d.Self?.HostName ?? "") } : { state: "missing", name: "" }
}

// The profile's id; "" for the network's own servers.
function dns(text) {
    const m = /^\s*Active Profile:.*\(([\w-]+)\)\s*$/m.exec(plain(text))
    return m && m[1] !== "default" ? m[1] : ""
}

// `on` is { dns, warp, tailscale }. The dns profile `warp` only steps aside for WARP: it does not mean that WARP is on.
function ownDns(on) { return on.dns !== "" && on.dns !== "warp" }

function vpnActive(on) {
    return on.warp === "on" ? "warp" : on.dns === "nextdns" ? "nextdns" : on.tailscale === "on" ? "tailscale" : ""
}

// The next thing to do on the way to `want` ("" is everything off): first off with what is on, then on. "" when it is done.
// Asked again after every step, so a newer wish simply changes the way.
function vpnStep(on, want) {
    if (want !== "warp" && on.warp === "on")
        return "warp-off"
    if (want !== "tailscale" && on.tailscale === "on")
        return "tailscale-off"
    if (want === "nextdns" ? on.dns !== "nextdns" : ownDns(on))
        return "dns:" + (want === "nextdns" ? "nextdns" : want === "warp" ? "warp" : "default")
    if (want === "warp" && on.warp !== "on")
        return "warp-on"
    if (want === "tailscale" && on.tailscale !== "on")
        return "tailscale-on"
    return ""
}

// ===== Waydroid =====

function waydroid(text) {
    const field = name => (new RegExp("^" + name + ":\\s*(\\w+)", "m").exec(plain(text)) ?? ["", ""])[1].toLowerCase()
    const session = field("Session")
    return session === "" ? { session: "missing", container: "" } : { session: session, container: field("Container") }
}

// ===== typing =====

function fcitx(text) {
    const t = plain(text).trim()
    return /^[\w@.-]+$/.test(t) ? t : ""
}

// The input methods of the first group in ~/.config/fcitx5/profile, in its order.
function inputMethods(profile) {
    const found = []
    let inside = false
    for (const line of plain(profile).split("\n")) {
        if (line.startsWith("["))
            inside = /^\[Groups\/0\/Items\/\d+\]/.test(line)
        else if (inside && line.startsWith("Name="))
            found.push(line.slice(5).trim())
    }
    return found
}

function language(id) {
    if (/^(lotus|unikey|bamboo|vn)/i.test(id))
        return "vi"
    if (/^(anthy|mozc|kkc|skk)/i.test(id))
        return "ja"
    return /^keyboard-(us|gb)/.test(id) ? "en" : ""
}

// ===== sound =====

// The PipeWire presets are sinks of their own, called <device>_<preset>[_unbalanced].
const PRESETS = [["neutral_eq", "Neutral"], ["harman_modern", "Harman"], ["raw", "No EQ"]]

function outputOf(sink) {
    const id = String(sink.name), text = String(sink.description || id)
    for (const [key, label] of PRESETS) {
        const m = new RegExp("^(.+)_" + key + "(_unbalanced)?$").exec(id)
        if (m)
            return { key: m[1], kind: "headphones", device: text.replace(/\s+(Neutral|Harman|Raw|\[|\().*$/, ""), label: label + (m[2] ? " Unbalanced" : "") }
    }
    const inBrackets = /\[([^\]]+)\]/.exec(text)
    if (/hdmi|displayport/i.test(id))
        return { key: id, kind: "hdmi", device: inBrackets ? inBrackets[1] : "HDMI", label: "" }
    if (/^alsa_output\.pci-/.test(id))
        return { key: id, kind: "speaker", device: "Laptop", label: "" }
    return { key: id, kind: /^bluez/.test(id) ? "bluetooth" : "usb", device: text.replace(/\s*\[.*$/, ""), label: "" }
}

// [{ device, kind, presets: [{ id, label }] }], headphones first. The hardware behind the presets says "[Hardware - ...]":
// playing straight into it goes round the preset, so it is only listed while it is `current`.
function eq(sinks, current) {
    const devices = []
    for (const sink of Array.isArray(sinks) ? sinks : []) {
        if (!sink?.name || (/\[Hardware/.test(sink.description) && sink.name !== current))
            continue
        const o = outputOf(sink)
        let device = devices.find(d => d.key === o.key)
        if (!device)
            devices.push(device = { key: o.key, device: o.device, kind: o.kind, presets: [] })
        device.presets.push({ id: sink.name, label: o.label })
    }
    const rank = d => ["headphones", "bluetooth", "usb", "speaker", "hdmi"].indexOf(d.kind)
    return devices.map((d, i) => [d, i]).sort((a, b) => rank(a[0]) - rank(b[0]) || a[1] - b[1]).map(([d]) => d)
}

function deviceOf(devices, id) { return devices.find(d => d.presets.some(p => p.id === id)) ?? null }

// The preset after `id` on the same device; "" when it has no other.
function nextPreset(devices, id) {
    const presets = deviceOf(devices, id)?.presets ?? []
    return presets.length < 2 ? "" : presets[(presets.findIndex(p => p.id === id) + 1) % presets.length].id
}

// ===== displays =====

// `text` is `niri msg --json outputs`: an output that is switched off stays listed, without a place.
function displays(text, mirrored) {
    const all = json(text)
    if (!all)
        return { mode: "", laptop: "", outside: [] }
    const names = Object.keys(all), isLaptop = n => /^(eDP|LVDS|DSI)/.test(n), isOn = n => !!all[n]?.logical
    const laptop = names.find(isLaptop) ?? "", outside = names.filter(n => !isLaptop(n))
    const title = n => {
        const make = String(all[n]?.make ?? "").split(/\s+/)[0]
        return /^asus/i.test(make) ? "ASUS" : make && make !== "Unknown" ? make : n
    }
    const lit = outside.some(isOn)
    return {
        mode: !lit ? "pc" : !isOn(laptop) ? "second" : mirrored ? "mirror" : "extend",
        laptop: laptop,
        outside: outside.map(n => ({ name: n, title: title(n) }))
    }
}

// The monitor the phone opens on again after they changed: its own, else the laptop's, else the first; "" when there is none.
function landing(names, wanted) {
    return names.includes(wanted) ? wanted : names.find(n => /^(eDP|LVDS|DSI)/.test(n)) ?? names[0] ?? ""
}

// ===== quiet =====

// When "hour" or "morning" (07:00) ends, in ms; 0 for anything else.
function quietUntil(choice, now) {
    if (choice === "hour")
        return now + 3600000
    if (choice !== "morning")
        return 0
    const end = new Date(now)
    end.setHours(7, 0, 0, 0)
    if (end.getTime() <= now)
        end.setDate(end.getDate() + 1)
    return end.getTime()
}

if (typeof module !== "undefined") module.exports = { warp, tailscale, dns, vpnActive, vpnStep, waydroid, fcitx, inputMethods, language, eq, deviceOf, nextPreset, displays, landing, quietUntil }
