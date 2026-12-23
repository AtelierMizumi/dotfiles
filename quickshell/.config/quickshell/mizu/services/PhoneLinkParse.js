// Pure parsing and safe argv builders for OnePlus 13 remote control (adb + scrcpy 5.1).
// Never targets Waydroid (192.168.240.112:5555).

var WAYDROID_SERIAL = "192.168.240.112:5555"
var PACKAGE_RE = /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$/
var KEYCODES = { home: 3, back: 4, recents: 187, power: 26 }

function isAllowedSerial(serial) {
    return typeof serial === "string" && serial.length > 0 && serial !== WAYDROID_SERIAL
}

function pickDevice(adbText) {
    if (!adbText || typeof adbText !== "string")
        return null
    var lines = adbText.split(/\r?\n/)
    var usb = null
    var wifi = null
    var fallback = null
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line === "" || line.indexOf("List of devices") === 0 || line.indexOf("*") === 0)
            continue
        var parts = line.split(/\s+/)
        if (parts.length < 2)
            continue
        var serial = parts[0]
        var state = parts[1]
        // Waydroid also when it has another address.
        if (!isAllowedSerial(serial) || /waydroid/i.test(line))
            continue
        if (state !== "device" && state !== "unauthorized" && state !== "offline")
            continue
        var model = ""
        var isUsb = serial.indexOf(":") === -1
        for (var j = 2; j < parts.length; j++) {
            if (parts[j].indexOf("model:") === 0)
                model = parts[j].slice(6)
            else if (parts[j].indexOf("usb:") === 0)
                isUsb = true
        }
        var entry = { serial: serial, transport: isUsb ? "usb" : "wifi", model: model, state: state }
        if (state === "device") {
            if (isUsb && !usb)
                usb = entry
            else if (!isUsb && !wifi)
                wifi = entry
        } else if (!fallback) {
            fallback = entry
        }
    }
    return usb || wifi || fallback
}

function mirrorArgs(serial, opts) {
    if (!isAllowedSerial(serial))
        return []
    var o = opts || {}
    var args = [
        "--serial", serial,
        "--window-title=mizu-oneplus-mirror",
        "--window-borderless",
        "--no-audio",
        "-K",
        "-w",
        "--video-codec=" + (o.codec || "h265"),
        "--video-bit-rate=" + (o.bitrate || "16M"),
        "--max-fps=" + String(o.fps || 120),
        "--max-size=" + String(o.maxSize || 1920)
    ]
    if (o.screenOff !== false)
        args.push("-S")
    if (o.width > 0 && o.height > 0) {
        args.push("--window-width=" + String(Math.round(o.width)))
        args.push("--window-height=" + String(Math.round(o.height)))
    }
    if (typeof o.x === "number" && typeof o.y === "number") {
        args.push("--window-x=" + String(Math.round(o.x)))
        args.push("--window-y=" + String(Math.round(o.y)))
    }
    return args
}

function appArgs(serial, pkg) {
    if (!isAllowedSerial(serial) || !PACKAGE_RE.test(String(pkg || "")))
        return []
    return [
        "--serial", serial,
        "--new-display=752x1656/320",
        "--start-app=" + pkg,
        "--window-title=mizu-oneplus-app-" + pkg,
        "--window-borderless",
        "--no-audio",
        "--video-codec=h265",
        "--video-bit-rate=8M",
        "--max-fps=60"
    ]
}

function keyCode(name) {
    return KEYCODES[name] || 0
}

if (typeof module !== "undefined")
    module.exports = { isAllowedSerial, pickDevice, mirrorArgs, appArgs, keyCode }
