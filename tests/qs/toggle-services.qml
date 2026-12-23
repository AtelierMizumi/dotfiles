import QtQuick
import Quickshell
import qs.services

// Runs the services behind the Control Centre's tiles against stand-in programs (scripts/dev/fake-tools.sh) and prints what
// they say. tests/test_mizu_toggle_services.py reads it.
ShellRoot {
    id: root

    function say(what, value) { console.log("SAY " + what + "|" + JSON.stringify(value)) }
    readonly property var steps: [
        [900, () => {
            say("available", [VpnService.available, EqService.available, InputMethodService.available, DisplayModeService.available, WaydroidService.available])
            say("vpn", VpnService.active)
            say("eq", EqService.current)
            say("typing", [InputMethodService.current, InputMethodService.methods])
            say("last", VpnService.last)
            VpnService.use("nextdns")
            VpnService.use("tailscale")
            EqService.next()
            InputMethodService.next()
            WaydroidService.stop()
            QuietTimer.start("hour")
        }],
        [2600, () => {
            say("vpn after two taps", [VpnService.active, VpnService.isOn("nextdns"), VpnService.busy, VpnService.error, VpnService.last])
            say("eq after next", EqService.current)
            say("typing after next", InputMethodService.current)
            say("waydroid after stop", WaydroidService.running)
            say("quiet", [SettingsService.flag("notify.on"), Math.round((QuietTimer.until - Date.now()) / 60000)])
            SettingsService.set("notify.on", true)
            VpnService.toggle()
            InputMethodService.watched = false
        }],
        [1500, () => {
            say("quiet ended by hand", QuietTimer.until)
            say("vpn after toggle", VpnService.active)
            Quickshell.execDetached(["sh", "-c", "echo tailscale >" + Quickshell.env("FAKE_STATE") + "/fail"])
            again.start()
        }]
    ]
    property int at: 0

    Component.onCompleted: {
        QuietTimer.refresh()
        for (const s of [VpnService, EqService, InputMethodService, DisplayModeService, WaydroidService])
            s.watched = true
        next.interval = steps[0][0]
        next.start()
    }
    Timer {
        id: next
        onTriggered: {
            root.steps[root.at][1]()
            root.at++
            if (root.at < root.steps.length) {
                interval = root.steps[root.at][0]
                restart()
            }
        }
    }
    Timer { id: again; interval: 200; onTriggered: { VpnService.toggle(); last.start() } }
    Timer {
        id: last
        interval: 1200
        onTriggered: {
            root.say("vpn when it fails", [VpnService.active, VpnService.busy, VpnService.error])
            console.log("SAY end|0")
            Qt.quit()
        }
    }
}
