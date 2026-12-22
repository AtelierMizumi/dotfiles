pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common

// Ref-counted audio spectrum analyzer fed from the default output monitor (never the mic).
// Sleeps completely (process stopped) when no visible visualizer holds a reference, when
// media is paused, or while the lockscreen is up.
Singleton {
    id: root

    property int consumers: 0
    property bool playing: false
    property var bands: [
        0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0
    ]
    property real bass: 0
    property bool beat: false

    readonly property bool wanted: root.consumers > 0 && root.playing && !LockState.locked
    readonly property string scriptPath: Directories.script("spectrum.py")

    function acquire() {
        root.consumers = root.consumers + 1
    }

    function release() {
        root.consumers = Math.max(0, root.consumers - 1)
    }

    function setPlaying(isPlaying) {
        root.playing = !!isPlaying
    }

    onWantedChanged: {
        if (!wanted) {
            root.bands = [
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0
            ]
            root.bass = 0
            root.beat = false
        }
    }

    Process {
        id: proc
        running: root.wanted
        command: ["python3", "-u", root.scriptPath]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(/\s+/)
                if (parts.length < 34)
                    return
                const next = new Array(32)
                for (let i = 0; i < 32; i++) {
                    const v = parseFloat(parts[i])
                    next[i] = isNaN(v) ? 0 : Math.max(0, Math.min(1, v))
                }
                root.bands = next
                const b = parseFloat(parts[32])
                root.bass = isNaN(b) ? 0 : b
                root.beat = parts[33] === "1"
            }
        }
    }
}
