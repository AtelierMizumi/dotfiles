pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import "ToggleParse.js" as P

// NextDNS, Cloudflare WARP or Tailscale: one of them, or none. `use` turns off whatever else is on first. It goes step by
// step and looks at the wish again before each one, so of two quick taps the last wins; a step that runs is never cut off
// (`dns switch` checks and rolls back by itself, and may ask for the password).
Singleton {
    id: root

    property alias watched: tool.watched
    property alias near: tool.near
    property bool available: false
    readonly property bool busy: tool.busy || want !== null
    property alias error: tool.error

    property var on: ({ dns: "", warp: "missing", tailscale: "missing" })
    property bool dnsThere: false
    property string tailscaleName: ""
    readonly property string active: P.vpnActive(on)
    readonly property bool warpWaitsForTerms: on.warp === "terms"
    property var want: null                // where it is going; null: nowhere
    property string last: ""               // the one a tap brings back

    function has(id) {
        return id === "nextdns" ? dnsThere : id === "warp" ? on.warp !== "missing" : on.tailscale !== "missing"
    }
    function usable(id) {
        return id === "nextdns" ? dnsThere : id === "warp" ? on.warp === "on" || on.warp === "off" : on.tailscale === "on" || on.tailscale === "off"
    }
    // Is it on, whatever else is?
    function isOn(id) { return id === "nextdns" ? on.dns === "nextdns" : on[id] === "on" }

    function refresh() { tool.refresh() }
    function use(id) {
        if (id !== "" && !usable(id))
            return
        if (id !== "")
            remember(id)
        want = id
        if (!tool.busy)
            next()
    }
    function toggle() {
        const going = want ?? active
        use(going !== "" ? "" : usable(last) ? last : ["nextdns", "warp", "tailscale"].find(id => usable(id)) ?? "")
    }

    property string step: ""
    function next() {
        step = want === null ? "" : P.vpnStep(on, want)
        if (step === "") {
            want = null
            return
        }
        if (step.startsWith("dns:"))
            tool.run(["dns", "switch", step.slice(4)], 0)
        else
            tool.run({ "warp-off": ["warp-cli", "disconnect"], "warp-on": ["warp-cli", "connect"],
                "tailscale-off": ["tailscale", "down"], "tailscale-on": ["tailscale", "up", "--timeout=15s"] }[step], 20)
    }
    function did(step) {
        const now = Object.assign({}, on), [what, to] = step.startsWith("dns:") ? ["dns", step.slice(4)] : step.split("-")
        now[what] = to === "default" ? "" : to
        on = now
    }
    function remember(id) {
        if (last === id)
            return
        last = id
        Quickshell.execDetached(["sh", Directories.script("state/phone-state.sh"), "save", "vpn", id])
    }

    ToggleTool {
        id: tool
        ask: "timeout 3 dns status 2>&1; echo ___; timeout 3 warp-cli status 2>&1; echo ___; timeout 3 tailscale status --json --peers=false 2>/dev/null"
        onAnswered: text => {
            const [dns, warp, ts] = tool.parts(text, 3), t = P.tailscale(ts)
            root.dnsThere = dns.includes("Active Profile")
            root.tailscaleName = t.name
            root.on = { dns: P.dns(dns), warp: P.warp(warp), tailscale: t.state }
            root.available = root.dnsThere || root.on.warp !== "missing" || root.on.tailscale !== "missing"
            if (root.active !== "" && root.want === null)
                root.remember(root.active)
        }
        onFinished: ok => {
            if (ok)
                root.did(root.step)
            else if (P.vpnStep(root.on, root.want ?? "") === root.step)
                root.want = null           // it would only fail again; a newer wish goes on
            root.next()
        }
    }
    Process {
        running: true
        command: ["sh", Directories.script("state/phone-state.sh"), "load", "vpn"]
        stdout: StdioCollector { onStreamFinished: if (root.last === "") root.last = text.trim() }
    }
}
