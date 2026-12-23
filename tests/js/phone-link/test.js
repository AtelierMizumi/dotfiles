// Pure parsing & argv construction for PhoneLinkService (OnePlus 13 via adb + scrcpy 5.1).
const assert = require("assert")
const P = require(require("../lib/locate.js")("services/PhoneLinkParse.js"))

// Skips Waydroid, prefers direct USB over TCP/IP.
const both = [
    "List of devices attached",
    "192.168.240.112:5555   device product:waydroid_x86_64 model:Waydroid_x86_64_Device transport_id:1",
    "d958c8cd               device usb:3-1 product:PJZ110 model:PJZ110 device:OP5D0DL1 transport_id:115",
    "192.168.1.4:5555       device product:PJZ110 model:PJZ110 device:OP5D0DL1 transport_id:14"
].join("\n")
assert.deepStrictEqual(P.pickDevice(both), {
    serial: "d958c8cd",
    transport: "usb",
    model: "PJZ110",
    state: "device"
})

// Falls back to Wi-Fi when USB is absent, still skipping Waydroid.
const wifiOnly = [
    "List of devices attached",
    "192.168.240.112:5555   device model:Waydroid transport_id:1",
    "192.168.1.4:5555       device product:PJZ110 model:PJZ110 device:OP5D0DL1 transport_id:14"
].join("\n")
assert.deepStrictEqual(P.pickDevice(wifiOnly), {
    serial: "192.168.1.4:5555",
    transport: "wifi",
    model: "PJZ110",
    state: "device"
})

// Only Waydroid connected -> null (never target Waydroid).
assert.strictEqual(P.pickDevice("List of devices attached\n192.168.240.112:5555 device model:Waydroid\n"), null)

// Waydroid at another address is still Waydroid.
assert.strictEqual(P.pickDevice("List of devices attached\n192.168.250.7:5555 device product:lineage_waydroid_x86_64 model:WayDroid_x86_64_Device\n"), null)

// Unauthorized / offline devices are reported as not ready, never mirrored.
const unauth = "List of devices attached\nd958c8cd unauthorized usb:3-1 transport_id:2\n"
assert.deepStrictEqual(P.pickDevice(unauth), {
    serial: "d958c8cd",
    transport: "usb",
    model: "",
    state: "unauthorized"
})

// Empty or error output -> null.
assert.strictEqual(P.pickDevice(""), null)
assert.strictEqual(P.pickDevice("adb: command not found"), null)

// scrcpy mirror argv always names explicit --serial, borderless, VA-API friendly h265.
const mirrorArgs = P.mirrorArgs("d958c8cd", { width: 420, height: 917, screenOff: true, fps: 120, bitrate: "16M" })
assert.ok(mirrorArgs.includes("--serial") && mirrorArgs[mirrorArgs.indexOf("--serial") + 1] === "d958c8cd")
assert.ok(mirrorArgs.includes("--window-borderless"))
assert.ok(mirrorArgs.includes("--window-title=mizu-oneplus-mirror"))
assert.ok(mirrorArgs.includes("--window-width=420"))
assert.ok(mirrorArgs.includes("--window-height=917"))
assert.ok(mirrorArgs.includes("-S"))
assert.ok(mirrorArgs.includes("-K"))
assert.ok(mirrorArgs.includes("--video-codec=h265"))
assert.ok(mirrorArgs.includes("--max-fps=120"))

// Never builds argv for Waydroid or empty serial.
assert.deepStrictEqual(P.mirrorArgs("192.168.240.112:5555", {}), [])
assert.deepStrictEqual(P.mirrorArgs("", {}), [])

// Floating virtual display app argv uses --new-display and --start-app.
const appArgs = P.appArgs("192.168.1.4:5555", "com.android.settings")
assert.ok(appArgs.includes("--serial") && appArgs[appArgs.indexOf("--serial") + 1] === "192.168.1.4:5555")
assert.ok(appArgs.includes("--new-display=752x1656/320"))
assert.ok(appArgs.includes("--start-app=com.android.settings"))
assert.ok(appArgs.includes("--window-borderless"))
assert.deepStrictEqual(P.appArgs("192.168.240.112:5555", "com.android.settings"), [])
assert.deepStrictEqual(P.appArgs("d958c8cd", "bad package; rm -rf /"), [])

// Remote keyevents whitelist.
assert.strictEqual(P.keyCode("home"), 3)
assert.strictEqual(P.keyCode("back"), 4)
assert.strictEqual(P.keyCode("recents"), 187)
assert.strictEqual(P.keyCode("power"), 26)
assert.strictEqual(P.keyCode("unknown"), 0)

// Wireless debugging validation and argv builders.
assert.strictEqual(P.parseHostPort(" 192.168.1.10:37123 "), "192.168.1.10:37123")
assert.strictEqual(P.parseHostPort("192.168.240.112:5555"), "")   // Waydroid blocked
assert.strictEqual(P.parseHostPort("192.168.1.10"), "")           // missing port
assert.strictEqual(P.parseHostPort("192.168.1.10:99999"), "")     // invalid port
assert.strictEqual(P.parseHostPort("192.168.1.10:0"), "")
assert.strictEqual(P.parseHostPort("bad host:5555"), "")
assert.strictEqual(P.parseHostPort("192.168.1.10:5555;id"), "")

assert.strictEqual(P.parsePairCode("123456"), "123456")
assert.strictEqual(P.parsePairCode("123 456"), "123456")
assert.strictEqual(P.parsePairCode("123-456"), "123456")
assert.strictEqual(P.parsePairCode("12345"), "")
assert.strictEqual(P.parsePairCode("abcdef"), "")

assert.deepStrictEqual(P.pairArgs("192.168.1.10:37123", "123 456"), ["pair", "192.168.1.10:37123", "123456"])
assert.deepStrictEqual(P.pairArgs("192.168.240.112:5555", "123456"), [])
assert.deepStrictEqual(P.pairArgs("192.168.1.10:37123", "12"), [])

assert.deepStrictEqual(P.connectArgs("192.168.1.10:41234"), ["connect", "192.168.1.10:41234"])
assert.deepStrictEqual(P.connectArgs("192.168.240.112:5555"), [])

assert.deepStrictEqual(P.disconnectArgs("192.168.1.10:41234"), ["disconnect", "192.168.1.10:41234"])
assert.deepStrictEqual(P.disconnectArgs("d958c8cd"), [])                // USB cannot disconnect
assert.deepStrictEqual(P.disconnectArgs("192.168.240.112:5555"), [])    // Waydroid blocked

// Wireless debugging lists the phone by its mDNS name: no ":" but it is not USB.
const mdns = "List of devices attached\nadb-d958c8cd-lhKyZX._adb-tls-connect._tcp device product:PJZ110 model:PJZ110 device:OP5D0DL1 transport_id:3\n"
assert.strictEqual(P.pickDevice(mdns).transport, "wifi")
assert.deepStrictEqual(P.disconnectArgs("adb-d958c8cd-lhKyZX._adb-tls-connect._tcp"),
    ["disconnect", "adb-d958c8cd-lhKyZX._adb-tls-connect._tcp"])

// The virtual camera holds a portrait frame (580x1280), so the capture never turns.
assert.ok(P.v4l2Args("d958c8cd", {}).includes("--capture-orientation=@0"))

// The camera is opened when scrcpy says the sink is up, not after a guessed delay.
assert.strictEqual(P.sinkStarted("INFO: v4l2 sink started to device: /dev/video10"), true)
assert.strictEqual(P.sinkStarted("[server] INFO: Device: [OnePlus] OnePlus PJZ110 (Android 16)"), false)
assert.strictEqual(P.sinkStarted(""), false)

console.log("phone link parse passed")
