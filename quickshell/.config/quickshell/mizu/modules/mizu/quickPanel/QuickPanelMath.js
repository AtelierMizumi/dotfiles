.pragma library
.import "../../common/functions/PhoneMath.js" as PM

// Pure math and geometry helpers for QuickPanel and LauncherPhone.

function buzzOffset(axis, buzzT, buzzAmount, buzzPulses, buzzBurstMs, buzzGapMs, buzzHz) {
    if (buzzT <= 0 || buzzAmount === 0)
        return 0
    const total = buzzPulses * buzzBurstMs + Math.max(0, buzzPulses - 1) * buzzGapMs
    const t = buzzT * total
    const period = buzzBurstMs + buzzGapMs
    const local = t % period
    if (local >= buzzBurstMs)
        return 0
    const k = local / buzzBurstMs
    const env = 1 - 0.55 * k * k
    const phase = 2 * Math.PI * buzzHz * local / 1000
    return buzzAmount * env * Math.sin(phase + axis * 1.3)
}

function faceCutoffAt(faceWidth, faceHeight, thickness, yaw, pitch, roll,
                      tiltYaw, tiltPitch, tiltRoll, perspective, pose,
                      shownHeight, fit, x, extraPx, turn) {
    const k = turn || 0
    const m = PM.baseFor(faceWidth, faceHeight, thickness,
                         yaw + tiltYaw * k,
                         pitch + tiltPitch * k,
                         roll + tiltRoll * k,
                         perspective, pose)
    const Y = (shownHeight + (extraPx || 0)) / fit
    const den = Y * m[13] - m[5]
    if (Math.abs(den) < 1e-9)
        return faceHeight
    return Math.min(faceHeight, (m[4] * x + m[7] - Y * (m[12] * x + m[15])) / den)
}

function faceRevealLeft(faceWidth, faceHeight, thickness, yaw, pitch, roll,
                        tiltYaw, tiltPitch, tiltRoll, perspective, pose,
                        shownHeight, fit, bounce) {
    const baseLeft = faceCutoffAt(faceWidth, faceHeight, thickness, yaw, pitch, roll,
                                  tiltYaw, tiltPitch, tiltRoll, perspective, pose,
                                  shownHeight, fit, 0, 0, 0)
    let reach = baseLeft
    const ks = [0, 0.05, 0.1, 0.15]
    for (let i = 0; i < ks.length; i++) {
        reach = Math.max(reach, faceCutoffAt(faceWidth, faceHeight, thickness, yaw, pitch, roll,
                                             tiltYaw, tiltPitch, tiltRoll, perspective, pose,
                                             shownHeight, fit, 0, bounce, ks[i]))
    }
    return Math.max(0, reach - baseLeft)
}

function alertLift(faceWidth, faceHeight, thickness, yaw, pitch, roll,
                   perspective, pose, shownHeight, fit, alertMargin, uiScale) {
    const m = PM.baseFor(faceWidth, faceHeight, thickness, yaw, pitch, roll, perspective, pose)
    let low = 0
    const xs = [47, 607]
    for (let i = 0; i < xs.length; i++)
        low = Math.max(low, PM.apply(m, xs[i], 204, 0).y)
    return Math.max(0, shownHeight - (low * fit + alertMargin * uiScale))
}

function shouldUnloadAfterIdle(activeUse, timeoutSec) {
    return !activeUse && timeoutSec > 0
}
