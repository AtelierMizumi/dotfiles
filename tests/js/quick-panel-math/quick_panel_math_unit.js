// Unit tests for QuickPanelMath.js (modules/mizu/quickPanel/QuickPanelMath.js).
// Run: node quick_panel_math_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

const pmSrc = fs.readFileSync(locate("modules/common/functions/PhoneMath.js"), "utf8")
    .replace(".pragma library", "")
const PM = {}
new Function("PM", pmSrc + ";PM.baseFor=baseFor;PM.build=build;PM.apply=apply;")(PM)

const qpmSrc = fs.readFileSync(locate("modules/mizu/quickPanel/QuickPanelMath.js"), "utf8")
    .replace(".pragma library", "")
    .replace(/\.import\s+["'][^"']+["']\s+as\s+PM/, "")
const QPM = {}
new Function("PM", "QPM", qpmSrc + ";QPM.buzzOffset=buzzOffset;QPM.faceCutoffAt=faceCutoffAt;QPM.faceRevealLeft=faceRevealLeft;QPM.alertLift=alertLift;QPM.shouldUnloadAfterIdle=shouldUnloadAfterIdle;")(PM, QPM)

// ===== buzzOffset =====
assert.strictEqual(QPM.buzzOffset(0, 0, 9, 2, 340, 130, 15), 0, "buzzT <= 0 -> 0")
assert.strictEqual(QPM.buzzOffset(0, 0.5, 0, 2, 340, 130, 15), 0, "buzzAmount === 0 -> 0")
// total = 2*340 + 1*130 = 810. Quiet gap is local in [340, 470) => buzzT = 400/810
assert.strictEqual(QPM.buzzOffset(0, 400 / 810, 9, 2, 340, 130, 15), 0, "quiet gap -> 0")
// Inside first burst: t = 50ms => buzzT = 50/810
const bx = QPM.buzzOffset(0, 50 / 810, 9, 2, 340, 130, 15)
const by = QPM.buzzOffset(1, 50 / 810, 9, 2, 340, 130, 15)
assert.ok(Number.isFinite(bx) && Math.abs(bx) > 0 && Math.abs(bx) <= 9, "bounded non-zero oscillation in burst")
assert.notStrictEqual(bx, by, "axis 0 and axis 1 differ by phase")

// ===== faceCutoffAt, faceRevealLeft, alertLift =====
const W = 654, H = 1214, T = 26, R = 48, persp = 1800, pad = 24
const restPose = PM.build(W, H, T, R, 33, 18, 0, persp, pad)
const fit = 0.72
const shownHeight = 760

const cutLeft = QPM.faceCutoffAt(W, H, T, 33, 18, 0, -6, 10, 12, persp, restPose, shownHeight, fit, 0, 0, 0)
const cutRight = QPM.faceCutoffAt(W, H, T, 33, 18, 0, -6, 10, 12, persp, restPose, shownHeight, fit, W, 0, 0)
assert.ok(Number.isFinite(cutLeft) && cutLeft > 0 && cutLeft <= H, "cutLeft bounded")
assert.ok(Number.isFinite(cutRight) && cutRight > 0 && cutRight <= H, "cutRight bounded")

// Flat pose (0,0,0)
const flatPose = PM.build(W, H, T, R, 0, 0, 0, persp, pad)
const cutFlat = QPM.faceCutoffAt(W, H, T, 0, 0, 0, 0, 0, 0, persp, flatPose, shownHeight, fit, 0, 0, 0)
assert.ok(Number.isFinite(cutFlat) && cutFlat > 0 && cutFlat <= H, "flat cut bounded")

// den === 0 fallback -> returns faceHeight (using tilted pose where m[13] !== 0)
const mRest = PM.baseFor(W, H, T, 33, 18, 0, persp, restPose)
const zeroDenShown = (mRest[5] / mRest[13]) * fit
const zeroDen = QPM.faceCutoffAt(W, H, T, 33, 18, 0, -6, 10, 12, persp, restPose, zeroDenShown, fit, 0, 0, 0)
assert.strictEqual(zeroDen, H, "den === 0 fallback returns faceHeight")

// faceRevealLeft
const rev = QPM.faceRevealLeft(W, H, T, 33, 18, 0, -6, 10, 12, persp, restPose, shownHeight, fit, 34)
const revNoBounce = QPM.faceRevealLeft(W, H, T, 33, 18, 0, -6, 10, 12, persp, restPose, shownHeight, fit, 0)
const revNoTiltOrBounce = QPM.faceRevealLeft(W, H, T, 33, 18, 0, 0, 0, 0, persp, restPose, shownHeight, fit, 0)
assert.ok(Number.isFinite(rev) && rev > 0, "reveal > 0 with bounce=34")
assert.ok(rev > revNoBounce, "bounce=34 increases reveal beyond bounce=0")
assert.strictEqual(revNoTiltOrBounce, 0, "reveal === 0 when bounce=0 and no tilt")

// alertLift
const lift = QPM.alertLift(W, H, T, 33, 18, 0, persp, restPose, shownHeight, fit, 26, 1.0)
assert.ok(Number.isFinite(lift) && lift >= 0 && lift < shownHeight, "alertLift bounded")

// ===== shouldUnloadAfterIdle =====
assert.strictEqual(QPM.shouldUnloadAfterIdle(true, 300), false, "activeUse true -> never unload")
assert.strictEqual(QPM.shouldUnloadAfterIdle(false, 0), false, "timeoutSec === 0 -> never unload")
assert.strictEqual(QPM.shouldUnloadAfterIdle(false, -1), false, "timeoutSec < 0 -> never unload")
assert.strictEqual(QPM.shouldUnloadAfterIdle(false, 300), true, "!activeUse && timeoutSec > 0 -> unload")

console.log("quick_panel_math_unit ok")
