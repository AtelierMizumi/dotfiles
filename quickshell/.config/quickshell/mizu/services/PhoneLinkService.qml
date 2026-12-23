pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "PhoneLinkParse.js" as P

// Remote control for the owner's real OnePlus 13 via adb + scrcpy 5.1 (Way 1: borderless VA-API window).
// Never targets Waydroid (192.168.240.112:5555). Always passes an explicit --serial.
Singleton {
    id: root

    property bool near: false
    property bool available: false
    property bool busy: false
    property bool connected: false
    property string serial: ""
    property string transport: ""          // "usb" | "wifi" | ""
    property string model: ""
    property string state: ""              // "device" | "unauthorized" | "offline" | ""
    property bool mirroring: false
    property bool screenOff: true
    property string error: ""

    function refresh() {
        if (probe.running)
            return
        busy = true
        probe.running = true
    }

    function toggleMirror() {
        if (mirroring)
            stopMirror()
        else
            startMirror({})
    }

    function startMirror(opts) {
        if (!connected || state !== "device") {
            refresh()
            return
        }
        const args = P.mirrorArgs(serial, Object.assign({ width: 420, height: 917, screenOff: screenOff }, opts || {}))
        if (args.length === 0)
            return
        error = ""
        mirrorProc.command = ["scrcpy"].concat(args)
        mirrorProc.running = true
    }

    function stopMirror() {
        if (mirrorProc.running)
            mirrorProc.signal(15)
    }

    function setScreenOff(value) {
        screenOff = !!value
    }

    function openApp(pkg) {
        if (!connected || state !== "device")
            return
        const args = P.appArgs(serial, pkg)
        if (args.length === 0)
            return
        error = ""
        Quickshell.execDetached(["scrcpy"].concat(args))
    }

    function sendKey(name) {
        const code = P.keyCode(name)
        if (!connected || state !== "device" || code === 0)
            return
        Quickshell.execDetached(["timeout", "3", "adb", "-s", serial, "shell", "input", "keyevent", String(code)])
    }

    onNearChanged: if (near) refresh()
    Component.onDestruction: stopMirror()

    Timer {
        interval: 5000
        repeat: true
        running: root.near
        onTriggered: root.refresh()
    }

    Process {
        id: probe
        command: ["timeout", "3", "adb", "devices", "-l"]
        stdout: StdioCollector { id: probeOut }
        onExited: code => {
            root.busy = false
            if (code !== 0) {
                root.available = false
                root.connected = false
                root.serial = ""
                root.transport = ""
                root.model = ""
                root.state = ""
                return
            }
            root.available = true
            const dev = P.pickDevice(probeOut.text)
            if (!dev) {
                root.connected = false
                root.serial = ""
                root.transport = ""
                root.model = ""
                root.state = ""
                return
            }
            root.serial = dev.serial
            root.transport = dev.transport
            root.model = dev.model
            root.state = dev.state
            root.connected = dev.state === "device"
        }
    }

    Process {
        id: mirrorProc
        onRunningChanged: root.mirroring = running
        onExited: code => {
            root.mirroring = false
            if (code !== 0 && code !== 143)
                root.error = "scrcpy exited (" + code + ")"
        }
    }
}
