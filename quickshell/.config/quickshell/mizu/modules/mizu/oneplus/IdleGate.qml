import QtQuick
import Quickshell
import qs.services

// Keeps the phone's heavy window unloaded until it is needed, and unloads it again when it has been idle.
// Keeps the stage unloaded at cold boot (saving ~100+ MB RSS), wakes immediately
// on first use, stays resident across quick re-opens, and unloads after
// `timeoutSec` seconds of idle (0 = never unload once opened).
Scope {
    id: gate

    property bool activeUse: false
    property int timeoutSec: Number(SettingsService.get("panel.idleUnloadSec") ?? 0)
    property bool forceUnload: false
    property bool loaded: false

    function wake() {
        unloadTimer.stop()
        gcTimer.stop()
        if (gate.forceUnload && !gate.activeUse)
            return
        if (!gate.loaded)
            gate.loaded = true
    }

    function scheduleIfIdle() {
        if (gate.activeUse) {
            unloadTimer.stop()
            return
        }
        if (gate.forceUnload) {
            unloadTimer.stop()
            if (gate.loaded) {
                gate.loaded = false
                gcTimer.restart()
            }
            return
        }
        if (gate.timeoutSec > 0) {
            if (gate.loaded)
                unloadTimer.restart()
        } else {
            unloadTimer.stop()
        }
    }

    onActiveUseChanged: {
        if (gate.activeUse)
            gate.wake()
        else
            gate.scheduleIfIdle()
    }

    onForceUnloadChanged: gate.scheduleIfIdle()

    onTimeoutSecChanged: gate.scheduleIfIdle()

    Component.onCompleted: {
        if (gate.activeUse)
            gate.wake()
    }

    Timer {
        id: unloadTimer
        interval: Math.max(1000, gate.timeoutSec * 1000)
        onTriggered: {
            if (!gate.activeUse && (gate.forceUnload || gate.timeoutSec > 0)) {
                gate.loaded = false
                gcTimer.restart()
            }
        }
    }

    Timer {
        id: gcTimer
        interval: 1500
        onTriggered: {
            try {
                gc()
            } catch (e) {
            }
        }
    }
}
