import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services
import qs.modules.common.glass

// Fades between your desktop and the lockscreen.
//
// Once a session lock is engaged, the compositor draws nothing but the lock surface, so the lock surface can never show
// the desktop. This transparent window on the Overlay layer (one per screen, made by Lockscreen.qml) does it instead,
// while the session is still unlocked:
//
//   locking     the lockscreen fades in over the desktop; then the session lock engages with the same picture
//   unlocking   the session lock releases at once, and this window, already up with the same picture, fades out
//
// LockState.qml owns the phases; this file only draws them. For the length of the fade in, the session is not locked yet.
PanelWindow {
    id: win

    required property var modelData
    // The shared LockContext (only handed on to the picture below).
    required property var context

    screen: modelData

    // Mapped from the start of the lock ring until the end of the unlock
    // ring, and not at all the rest of the time.
    visible: LockState.phase !== "idle"

    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mizu-lock-ring"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Only one overlay drives the phase changes, the others just follow
    // (same idea as WallpaperLayer.qml's isPrimary).
    readonly property bool isPrimary: win.modelData === Quickshell.screens[0]

    // 0..1, driven Linear (the shader does its own easing).
    property real progress: 0
    // false while the lock is arriving, true while it is leaving.
    property bool leaving: false
    // Waiting for the picture (its wallpaper) before the lock ring starts.
    property bool armed: false

    // The lockscreen itself, exactly what the session lock will show.
    // Sized from the screen, not the window: the window has no size until
    // it is mapped, and the wallpaper should already be decoded at the
    // right size by then (the lock surface then finds it in the cache).
    LockHost {
        id: pic
        width: win.modelData.width
        height: win.modelData.height
        // Only exists from the start of a lock until the end of an unlock (the same time
        // the window is mapped). Idle, it is empty: no lockscreen tree, no wallpaper decode.
        live: LockState.phase !== "idle"
        context: win.context
        uiScale: ShellScale.forScreen(win.modelData)
        screenName: win.modelData ? win.modelData.name : ""
        // The whole picture fades as one, so nothing in it shows through anything else on the way.
        opacity: win.leaving ? 1 - win.progress : win.progress
        layer.enabled: opacity > 0 && opacity < 1
    }

    NumberAnimation {
        id: anim
        target: win
        property: "progress"
        from: 0.0
        to: 1.0
        duration: Glass.reduced ? Glass.fadeMs : LockState.ringMs
        easing.type: Easing.InOutQuad
        onFinished: {
            if (!win.isPrimary)
                return
            if (win.leaving)
                LockState.finishUnlock()
            else
                LockState.engage()
        }
    }

    // Starts the lock ring once the picture is ready, so the ring never
    // runs over a half-loaded wallpaper. The timer is the fallback (e.g.
    // no wallpaper set yet).
    function startLockRing() {
        if (!win.armed)
            return
        win.armed = false
        armTimeout.stop()
        anim.restart()
    }

    Timer {
        id: armTimeout
        // (Was 400. The lockscreen copy is built when the lock starts now, so the first lock
        // after a start may have to decode the wallpaper; this is only the fallback, the
        // ring starts as soon as the picture reports ready.)
        interval: 900
        onTriggered: win.startLockRing()
    }

    Connections {
        target: pic
        function onWallpaperReadyChanged() {
            if (pic.wallpaperReady)
                win.startLockRing()
        }
    }

    function syncPhase() {
        const ph = LockState.phase
        anim.stop()
        armTimeout.stop()
        win.armed = false

        if (ph === "locking" && win.isPrimary)
            console.log("LockRing: fading in, " + LockState.ringMs + " ms");

        if (ph === "locking") {
            // Order matters: progress first, so no frame ever shows
            // "unlocking" at the end of its range.
            win.progress = 0
            win.leaving = false
            win.armed = true
            armTimeout.start()
            if (pic.wallpaperReady)
                win.startLockRing()
        } else if (ph === "locked") {
            // Rest state: 100% lockscreen. (Looks identical to the start
            // of the unlock ring, so switching needs no frame.)
            win.leaving = false
            win.progress = 1
        } else if (ph === "unlocking") {
            win.progress = 0
            win.leaving = true
            anim.start()
        } else {
            win.leaving = false
            win.progress = 0
        }
    }

    Connections {
        target: LockState
        function onPhaseChanged() {
            win.syncPhase()
        }
    }
}
