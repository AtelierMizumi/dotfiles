pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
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
    property bool sinkReady: false          // the virtual camera has frames to read
    property bool restartWanted: false
    property bool screenOff: true
    property bool mirrorInPhone: SettingsService.get("phone.mirrorInPhone") === true
    property bool pairing: false
    property string pairMessage: ""
    property string error: ""

    // Target phone resolution for normalized tap/swipe mapping over adb.
    property string v4l2Device: "/dev/video10"
    property int phoneW: 1440
    property int phoneH: 3168

    function setMirrorInPhone(value) {
        const next = !!value
        if (mirrorInPhone === next)
            return
        mirrorInPhone = next
        SettingsService.set("phone.mirrorInPhone", mirrorInPhone)
        if (mirroring)
            startMirror({})
    }

    // The live way in: scripts/system/phone-control.py. Until it is ready, and if it cannot start, a gesture is sent
    // whole when it is over (sendTap, sendSwipe).
    property bool controlReady: false
    property int turn: 0                    // how the phone itself is turned, in quarters, counter-clockwise

    function control(line) {
        if (controlReady)
            controlProc.write(line + "\n")
    }
    function finger(what, nx, ny) { control(what + " " + nx.toFixed(5) + " " + ny.toFixed(5)) }      // d, m, u
    function wheel(nx, ny, dx, dy) { control(["s", nx.toFixed(5), ny.toFixed(5), dx.toFixed(3), dy.toFixed(3)].join(" ")) }
    function typed(evdev, down) { control("k " + evdev + (down ? " 1" : " 0")) }
    function letGo() { control("r") }
    function paste(text) {
        if (text !== "")
            control("p " + Qt.btoa(text))
    }

    function sendTap(nx, ny) {
        if (!connected || state !== "device")
            return
        const x = Math.round(Math.max(0, Math.min(1, nx)) * phoneW)
        const y = Math.round(Math.max(0, Math.min(1, ny)) * phoneH)
        Quickshell.execDetached(["timeout", "3", "adb", "-s", serial, "shell", "input", "tap", String(x), String(y)])
    }

    function sendSwipe(nx1, ny1, nx2, ny2, ms) {
        if (!connected || state !== "device")
            return
        const x1 = Math.round(Math.max(0, Math.min(1, nx1)) * phoneW)
        const y1 = Math.round(Math.max(0, Math.min(1, ny1)) * phoneH)
        const x2 = Math.round(Math.max(0, Math.min(1, nx2)) * phoneW)
        const y2 = Math.round(Math.max(0, Math.min(1, ny2)) * phoneH)
        const dur = Math.round(Math.max(80, Math.min(2000, ms || 220)))
        Quickshell.execDetached(["timeout", "4", "adb", "-s", serial, "shell", "input", "swipe", String(x1), String(y1), String(x2), String(y2), String(dur)])
    }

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
        const args = mirrorInPhone
            ? P.v4l2Args(serial, Object.assign({ device: v4l2Device, screenOff: screenOff }, opts || {}))
            : P.mirrorArgs(serial, Object.assign({ width: 420, height: 917, screenOff: screenOff }, opts || {}))
        if (args.length === 0)
            return
        error = ""
        if (mirrorProc.running) {
            // one writer at a time: the new one starts when the old one has left
            restartWanted = true
            mirrorProc.signal(15)
            return
        }
        // line buffered, or scrcpy says the sink is up only when it exits
        mirrorProc.command = ["stdbuf", "-oL", "-eL", "scrcpy"].concat(args)
        mirrorProc.running = true
    }

    function stopMirror() {
        restartWanted = false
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
        if (controlReady)
            control("b " + code)
        else
            Quickshell.execDetached(["timeout", "3", "adb", "-s", serial, "shell", "input", "keyevent", String(code)])
    }

    function pairWireless(address, code) {
        if (pairing)
            return
        const args = P.pairArgs(address, code)
        if (args.length === 0) {
            error = "Invalid IP:Port or 6-digit code"
            return
        }
        error = ""
        pairMessage = ""
        pairProc.command = ["timeout", "15", "adb"].concat(args)
        pairProc.running = true
    }

    function connectWireless(address) {
        if (pairing)
            return
        const args = P.connectArgs(address)
        if (args.length === 0) {
            error = "Invalid IP:Port"
            return
        }
        error = ""
        pairMessage = ""
        connectProc.command = ["timeout", "10", "adb"].concat(args)
        connectProc.running = true
    }

    function disconnectWireless() {
        const args = P.disconnectArgs(serial)
        if (args.length === 0)
            return
        error = ""
        pairMessage = ""
        disconnectProc.command = ["timeout", "5", "adb"].concat(args)
        disconnectProc.running = true
    }

    onNearChanged: if (near) refresh()
    Component.onDestruction: stopMirror()

    Timer {
        interval: 5000
        repeat: true
        running: root.near && !root.pairing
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
            if (root.connected) {
                root.error = ""
                root.pairMessage = ""
            }
        }
    }

    Process {
        id: mirrorProc
        onRunningChanged: {
            root.mirroring = running
            if (!running)
                root.sinkReady = false
        }
        stdout: SplitParser {
            onRead: line => {
                if (P.sinkStarted(line))
                    root.sinkReady = true
            }
        }
        onExited: code => {
            root.mirroring = false
            root.sinkReady = false
            if (root.restartWanted) {
                root.restartWanted = false
                Qt.callLater(() => root.startMirror({}))
            } else if (code !== 0 && code !== 143) {
                root.error = "scrcpy exited (" + code + ")"
            }
        }
    }

    Process {
        id: controlProc
        running: root.mirroring && root.mirrorInPhone && root.sinkReady
        command: ["python3", Directories.script("system/phone-control.py"), root.serial]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (line === "ready")
                    root.controlReady = true
                else if (/^turn [0-3]$/.test(line))
                    root.turn = Number(line.slice(5))
            }
        }
        stderr: SplitParser { onRead: line => console.warn("phone control:", line) }
        onRunningChanged: {
            if (!running) {
                root.controlReady = false
                root.turn = 0
            }
        }
    }

    Process {
        id: pairProc
        onRunningChanged: root.pairing = running || connectProc.running
        stdout: StdioCollector { id: pairOut }
        stderr: StdioCollector { id: pairErr }
        onExited: code => {
            const text = (pairOut.text + " " + pairErr.text).trim()
            if (code === 0 && /successfully paired/i.test(text)) {
                root.pairMessage = "Paired"
                root.error = ""
                root.refresh()
            } else {
                const msg = text.split(/\r?\n/).find(l => l.trim() !== "") || ""
                root.error = msg !== "" ? msg.slice(0, 72) : "Pairing failed (" + code + ")"
            }
        }
    }

    Process {
        id: connectProc
        onRunningChanged: root.pairing = running || pairProc.running
        stdout: StdioCollector { id: connectOut }
        stderr: StdioCollector { id: connectErr }
        onExited: code => {
            const text = (connectOut.text + " " + connectErr.text).trim()
            if (code === 0 && /connected to/i.test(text) && !/failed|cannot|unable/i.test(text)) {
                root.pairMessage = "Connected"
                root.error = ""
                root.refresh()
            } else {
                const msg = text.split(/\r?\n/).find(l => l.trim() !== "") || ""
                root.error = msg !== "" ? msg.slice(0, 72) : "Connect failed (" + code + ")"
            }
        }
    }

    Process {
        id: disconnectProc
        onExited: () => root.refresh()
    }
}
