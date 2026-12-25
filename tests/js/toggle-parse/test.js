// What the command line tools behind the Control Centre's tiles print, and what the shell makes of it. The files in
// fixtures/ are captured output with addresses, names and ids replaced. Texts written out here follow the tool's own source
// or documentation, because that state could not be captured without switching something for real.
const assert = require("assert")
const fs = require("fs"), path = require("path")
const T = require(require("../lib/locate.js")("services/ToggleParse.js"))
const fixture = name => fs.readFileSync(path.join(__dirname, "fixtures", name), "utf8")

// ===== WARP =====
assert.strictEqual(T.warp("Status update: Connected\nNetwork: healthy\n"), "on")
assert.strictEqual(T.warp("Status update: Connecting\nReason: Performing connectivity checks\n"), "on")
assert.strictEqual(T.warp("Status update: Disconnected\nReason: Manual Disconnection\n"), "off")
assert.strictEqual(T.warp("Status update: Unable to connect\n"), "off")
assert.strictEqual(T.warp(fixture("warp-terms.txt")), "terms", "the owner has to accept the terms once, in a terminal")
assert.strictEqual(T.warp("Unable to connect to the CloudflareWARP daemon: No such file or directory (os error 2)"), "missing")
assert.strictEqual(T.warp(""), "missing")

// ===== Tailscale =====
assert.deepStrictEqual(T.tailscale(fixture("tailscale-running.json")), { state: "on", name: "laptop" })
assert.deepStrictEqual(T.tailscale('{"BackendState":"Stopped","Self":{"HostName":"laptop"}}'), { state: "off", name: "laptop" })
assert.deepStrictEqual(T.tailscale('{"BackendState":"NeedsLogin"}'), { state: "login", name: "" })
for (const bad of ["", "failed to connect to local tailscaled", "null", "[]", '{"BackendState":3}'])
    assert.deepStrictEqual(T.tailscale(bad), { state: "missing", name: "" }, bad)

// ===== DNS =====
assert.strictEqual(T.dns(fixture("dns-warp.txt")), "warp")
assert.strictEqual(T.dns(fixture("dns-warp.txt").replace("Cloudflare WARP (Auto Overwrite)", "NextDNS").replace("(warp)", "(nextdns)")), "nextdns")
assert.strictEqual(T.dns("  Active Profile: Automatic (DHCP) (default)\n"), "", "the network's own")
assert.strictEqual(T.dns(""), "")
assert.strictEqual(T.dns("Traceback (most recent call last):\n  File ..."), "")

// ===== one VPN at a time =====
const now = { dns: "warp", warp: "off", tailscale: "on" }         // this machine on 2026-12-23
assert.strictEqual(T.vpnActive(now), "tailscale", "the dns profile `warp` only steps aside for WARP, it does not mean WARP is on")
assert.strictEqual(T.vpnActive({ dns: "nextdns", warp: "on", tailscale: "on" }), "warp")
assert.strictEqual(T.vpnActive({ dns: "nextdns", warp: "terms", tailscale: "on" }), "nextdns")
assert.strictEqual(T.vpnActive({ dns: "", warp: "missing", tailscale: "missing" }), "")

const APPLY = { "warp-off": s => s.warp = "off", "warp-on": s => s.warp = "on", "tailscale-off": s => s.tailscale = "off",
    "tailscale-on": s => s.tailscale = "on" }
function walk(state, want) {
    const s = Object.assign({}, state), steps = []
    for (let step; (step = T.vpnStep(s, want)) !== "";) {
        steps.push(step)
        step.startsWith("dns:") ? s.dns = step.slice(4) === "default" ? "" : step.slice(4) : APPLY[step](s)
        assert.ok(steps.length < 9, "it goes round in circles: " + steps)
        const on = [s.warp === "on", s.tailscale === "on", s.dns === "nextdns"].filter(Boolean).length
        assert.ok(on <= 1 || !step.endsWith("-on"), "two at once after " + steps)
    }
    return steps
}
assert.deepStrictEqual(walk(now, "nextdns"), ["tailscale-off", "dns:nextdns"])
assert.deepStrictEqual(walk(now, ""), ["tailscale-off"], "no password for a dns profile that does nothing")
assert.deepStrictEqual(walk({ dns: "nextdns", warp: "off", tailscale: "off" }, "warp"), ["dns:warp", "warp-on"])
assert.deepStrictEqual(walk({ dns: "nextdns", warp: "off", tailscale: "off" }, "tailscale"), ["dns:default", "tailscale-on"])
assert.deepStrictEqual(walk({ dns: "nextdns", warp: "on", tailscale: "on" }, ""), ["warp-off", "tailscale-off", "dns:default"], "all off means all")
assert.deepStrictEqual(walk({ dns: "nextdns", warp: "missing", tailscale: "missing" }, "nextdns"), [])
assert.deepStrictEqual(walk({ dns: "cloudflare", warp: "off", tailscale: "off" }, ""), ["dns:default"])

// ===== Waydroid =====
assert.deepStrictEqual(T.waydroid(fixture("waydroid-stopped.txt")), { session: "stopped", container: "" })
const running = "Session:\tRUNNING\nContainer:\tRUNNING\nVendor type:\tMAINLINE\nIP address:\t192.0.2.1\nSession user:\tuser(1000)\nWayland display:\twayland-1\n"
assert.deepStrictEqual(T.waydroid(running), { session: "running", container: "running" })
assert.deepStrictEqual(T.waydroid(running.replace("Container:\tRUNNING", "Container:\tFROZEN")), { session: "running", container: "frozen" })
assert.deepStrictEqual(T.waydroid(""), { session: "missing", container: "" })
assert.deepStrictEqual(T.waydroid("ERROR: WayDroid is not initialized, run \"waydroid init\""), { session: "missing", container: "" })

// ===== typing =====
assert.strictEqual(T.fcitx(fixture("fcitx.txt")), "lotus")
assert.strictEqual(T.fcitx(""), "")
assert.strictEqual(T.fcitx("E2026-12-23 16:56:05 remote.cpp:160] Could not open DBus connection"), "")
assert.deepStrictEqual(T.inputMethods(fixture("fcitx-profile.txt")), ["keyboard-us", "lotus", "anthy"])
assert.deepStrictEqual(T.inputMethods(""), [])
assert.deepStrictEqual(["lotus", "unikey", "anthy", "mozc", "keyboard-us", "pinyin"].map(T.language), ["vi", "vi", "ja", "ja", "en", ""])

// ===== headphones and other outputs =====
const sinks = JSON.parse(fixture("sinks.json"))
const strip = list => list.map(d => ({ device: d.device, presets: d.presets }))
assert.deepStrictEqual(strip(T.eq(sinks)), [
    { device: "ATH-M40x", presets: [
        { id: "ath_m40x_neutral_eq", label: "Neutral" },
        { id: "ath_m40x_harman_modern", label: "Harman" },
        { id: "ath_m40x_neutral_eq_unbalanced", label: "Neutral Unbalanced" },
        { id: "ath_m40x_harman_modern_unbalanced", label: "Harman Unbalanced" },
        { id: "ath_m40x_raw", label: "No EQ" }] },
    { device: "Tanchjim Bunny", presets: [{ id: "tanchjim_bunny_raw", label: "No EQ" }] },
    { device: "Laptop", presets: [{ id: "alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.HiFi__Speaker__sink", label: "" }] },
    { device: "VY249HGR", presets: [{ id: "alsa_output.pci-0000_01_00.1.hdmi-stereo", label: "" }] }
], "the DAC behind the presets is left out: its description says to keep it at 100 %")
assert.deepStrictEqual(T.eq(sinks).map(d => d.kind), ["headphones", "headphones", "speaker", "hdmi"])
const dac = "alsa_output.usb-ESS_ES9280_HiFi_Audio_1-00.analog-stereo"
assert.ok(T.eq(sinks, dac).some(d => d.presets.some(p => p.id === dac)), "unless it is the one in use")
assert.deepStrictEqual(strip(T.eq([{ name: "bluez_output.AA", description: "WH-1000XM4" }])), [{ device: "WH-1000XM4", presets: [{ id: "bluez_output.AA", label: "" }] }])
for (const bad of [[], null, undefined, "x", [null, {}]])
    assert.deepStrictEqual(T.eq(bad), [])

assert.strictEqual(T.nextPreset(T.eq(sinks), "ath_m40x_neutral_eq"), "ath_m40x_harman_modern")
assert.strictEqual(T.nextPreset(T.eq(sinks), "ath_m40x_raw"), "ath_m40x_neutral_eq", "round and round, within the device")
assert.strictEqual(T.nextPreset(T.eq(sinks), "tanchjim_bunny_raw"), "", "nothing to step to")
assert.strictEqual(T.nextPreset([], "x"), "")

// ===== displays =====
const outputs = JSON.parse(fixture("niri-outputs.json"))
const off = (...names) => JSON.stringify(Object.assign({}, outputs, ...names.map(n => ({ [n]: Object.assign({}, outputs[n], { logical: null }) }))))
assert.deepStrictEqual(T.displays(JSON.stringify(outputs), false), { mode: "extend", laptop: "eDP-1",
    outside: [{ name: "HDMI-A-1", title: "ASUS" }] })
assert.strictEqual(T.displays(JSON.stringify(outputs), true).mode, "mirror")
assert.strictEqual(T.displays(off("HDMI-A-1"), false).mode, "pc")
assert.strictEqual(T.displays(off("HDMI-A-1"), false).outside.length, 1, "switched off is still plugged in")
assert.strictEqual(T.displays(off("eDP-1"), false).mode, "second")
assert.deepStrictEqual(T.displays("Error: cannot connect", false), { mode: "", laptop: "", outside: [] })
assert.deepStrictEqual(T.displays("", false), { mode: "", laptop: "", outside: [] })

// where the phone comes back when monitors went or came
assert.strictEqual(T.landing(["eDP-1", "HDMI-A-1"], "HDMI-A-1"), "HDMI-A-1", "its monitor is still there")
assert.strictEqual(T.landing(["eDP-1"], "HDMI-A-1"), "eDP-1", "laptop only")
assert.strictEqual(T.landing(["HDMI-A-1", "eDP-1"], "DP-3"), "eDP-1")
assert.strictEqual(T.landing(["HDMI-A-1"], "eDP-1"), "HDMI-A-1", "external only")
assert.strictEqual(T.landing([], "eDP-1"), "", "none yet: wait")

// ===== quiet until =====
const at = (d, h, m) => new Date(2026, 11, d, h, m).getTime()
assert.strictEqual(T.quietUntil("hour", at(23, 23, 10)), at(24, 0, 10))
assert.strictEqual(T.quietUntil("morning", at(23, 23, 10)), at(24, 7, 0))
assert.strictEqual(T.quietUntil("morning", at(23, 5, 0)), at(23, 7, 0))
assert.strictEqual(T.quietUntil("morning", at(23, 7, 0)), at(24, 7, 0))
assert.strictEqual(T.quietUntil("nonsense", at(23, 5, 0)), 0)
console.log("toggle parse passed")
