import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import "TopProcesses.js" as T

// The five busiest programs and how awake the graphics chip is, while something shows them (`wanted`). Not a singleton:
// the panel that needs it owns it, and it goes with the panel.
Scope {
    id: root

    property bool wanted: true
    property string sortBy: "cpu"
    property var programsCpu: []
    property var programsMem: []
    readonly property var programs: root.sortBy === "mem" ? root.programsMem : root.programsCpu
    property int cpuTempC: 0
    property bool cpuTempKnown: false
    property int cores: 1
    property int gpuPercent: 0
    property bool gpuKnown: false
    readonly property string script: Directories.script("system/top-processes.sh")
    property var before: null
    property double beforeMs: 0

    function closable(program) { return T.closable(program) }
    function label(program) { return T.label(program.name, SettingsService.get("system.language") !== "en") }
    function iconName(program) { return program ? T.iconName(program.name) : "" }
    function close(program) {
        if (!T.closable(program))
            return
        closer.command = ["sh", root.script, "close", ...program.processes.map(p => p.pid + ":" + p.start)]
        closer.running = true
    }

    Process { id: closer; onExited: looker.running = true }
    Process {
        id: looker
        command: ["sh", root.script, "look"]
        stdout: StdioCollector {
            onStreamFinished: {
                const now = Date.now(), look = T.parse(text)
                const seconds = Math.max(0.1, (now - root.beforeMs) / 1000)
                root.cores = look.cores
                root.cpuTempKnown = look.cpuTempC !== null
                if (look.cpuTempC !== null)
                    root.cpuTempC = look.cpuTempC
                root.programsMem = T.rank(root.before, look, seconds, 5, "mem")
                if (root.before)
                    root.programsCpu = T.rank(root.before, look, seconds, 5, "cpu")
                root.before = look
                root.beforeMs = now
            }
        }
    }

    // Intel's counter of milliseconds spent asleep. Reading it wakes nothing, unlike asking the NVIDIA card.
    property double asleep: -1
    property double asleepMs: 0
    FileView {
        id: rc6
        path: "/sys/class/drm/card1/gt/gt0/rc6_residency_ms"
        printErrors: false
        blockLoading: true
        onLoadFailed: if (path.indexOf("card1") > 0) path = path.replace("card1", "card0")
    }
    function readGpu() {
        rc6.reload()
        const value = Number(rc6.text()), now = Date.now()
        if (!(value > 0))
            return
        if (root.asleep >= 0 && now > root.asleepMs) {
            root.gpuPercent = Math.max(0, Math.min(100, Math.round(100 * (1 - (value - root.asleep) / (now - root.asleepMs)))))
            root.gpuKnown = true
        }
        root.asleep = value
        root.asleepMs = now
    }

    Timer {
        // The first look only sets the mark; the second one comes soon, so the list is not empty for long.
        interval: root.programsCpu.length === 0 ? 700 : 2000
        repeat: true
        running: root.wanted
        triggeredOnStart: true
        onTriggered: { if (!looker.running) looker.running = true; root.readGpu() }
    }
}
