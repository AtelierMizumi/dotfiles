pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

// The decorative widgets: the record (disc), the sun's arc (sky) and the picture frame (photo). Off until chosen in Settings.
// Each has what DeskCard.qml asks of a service; all three are kept in one file (scripts/state/decor-state.sh).
//   qs -c mizu ipc call decor toggle disc | sky | photo
Singleton {
    id: root

    property bool loaded: false
    property int skipped: 0                    // pictures clicked past in the frame
    readonly property Spot disc: Spot {}
    readonly property Spot sky: Spot {}
    readonly property Spot photo: Spot {}
    readonly property var all: ({ disc: root.disc, sky: root.sky, photo: root.photo })

    component Spot: QtObject {
        readonly property bool loaded: root.loaded
        property bool shown: false
        property real posX: -1
        property real posY: -1
        property real posScale: 0
        property string screenName: ""
        function setShown(value) { shown = value; root.persist() }
        function setPosition(x, y, screen, scale) {
            if (!root.loaded)
                return
            posX = x
            posY = y
            if (scale > 0) posScale = scale
            if (screen) screenName = screen
            root.persist()
        }
    }

    function skip() { root.skipped++; root.persist() }

    function snapshot() {
        const out = { skipped: root.skipped }
        for (const id in root.all) {
            const s = root.all[id]
            out[id] = { x: s.posX, y: s.posY, scale: s.posScale, screen: s.screenName, shown: s.shown }
        }
        return JSON.stringify(out)
    }

    function restore(text) {
        try {
            const saved = JSON.parse(text)
            root.skipped = Math.max(0, Math.floor(Number(saved.skipped) || 0))
            for (const id in root.all) {
                const from = saved[id], to = root.all[id]
                if (!from)
                    continue
                if (typeof from.x === "number") to.posX = from.x
                if (typeof from.y === "number") to.posY = from.y
                if (from.scale > 0) to.posScale = from.scale
                if (typeof from.screen === "string") to.screenName = from.screen
                to.shown = from.shown === true
            }
        } catch (e) {
            // Never used, or unreadable: all off.
        }
        root.loaded = true
    }

    readonly property string script: Directories.script("state/decor-state.sh")
    Process {
        running: true
        command: ["sh", root.script, "load"]
        stdout: StdioCollector { onStreamFinished: root.restore(text) }
    }
    function persist() { if (root.loaded) later.restart() }
    // One save at a time; a change during one is saved after it.
    Timer {
        id: later
        interval: 200
        onTriggered: saver.running ? later.restart() : saver.exec(["sh", root.script, "save", root.snapshot()])
    }
    Process { id: saver }

    IpcHandler {
        target: "decor"
        function toggle(id: string): void { const s = root.all[id]; if (s) s.setShown(!s.shown) }
        function status(): string { return root.snapshot() }
    }
}
