// Unit tests for CanvasBrightness.js (modules/common/functions/CanvasBrightness.js)
// and verification that LauncherLcd.qml and QuickPanelFace.qml (or QuickPanelBanner.qml) delegate to it.
// Run: node brightness_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

const src = fs.readFileSync(locate("modules/common/functions/CanvasBrightness.js"), "utf8")
    .replace(".pragma library", "")
const CB = {}
new Function("CB", src + ";CB.brightness=brightness;")(CB)

const ctxWith = pixels => ({ getImageData: () => ({ data: Uint8ClampedArray.from(pixels.flat()) }) })
const transparent = ctxWith([[0, 0, 0, 0], [0, 0, 0, 0]])
const black = ctxWith([[0, 0, 0, 255], [0, 0, 0, 255]])
const white = ctxWith([[255, 255, 255, 255], [255, 255, 255, 255]])
const half = ctxWith([[255, 255, 255, 255], [0, 0, 0, 255]])

assert.strictEqual(CB.brightness(transparent, 0, 0, 1, 1), -1, "CanvasBrightness.js: no pixels must be reported as -1")
assert.ok(CB.brightness(black, 0, 0, 1, 1) < 0.01, "CanvasBrightness.js: black")
assert.ok(CB.brightness(white, 0, 0, 1, 1) > 0.99, "CanvasBrightness.js: white")
const mid = CB.brightness(half, 0, 0, 1, 1)
assert.ok(mid > 0.4 && mid < 0.6, "CanvasBrightness.js: half black, half white is about 0.5 (got " + mid + ")")

for (const rel of ["modules/mizu/launcher/LauncherLcd.qml", "modules/mizu/quickPanel/QuickPanelBanner.qml"]) {
    const text = fs.readFileSync(locate(rel), "utf8")
    assert.ok(text.includes("CanvasBrightness.js"), rel + " must import CanvasBrightness.js")
    assert.strictEqual(text.includes("function brightness("), false, rel + " must not duplicate function brightness(")
}

console.log("brightness_unit ok")
