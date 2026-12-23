import QtQuick
import Quickshell
import Quickshell.Io

// One command line tool behind a tile: asks it how things are, and runs what the user pressed, one command at a time.
// The shell never waits for it. Each command of a question gets 3 seconds (`timeout 3` in `ask`). It is asked when the phone opens, after every action, and
// every 5 seconds only while the tile's own panel is open (`near`).
Scope {
    id: root

    property string ask: ""                // a shell script; its output goes to `answered`
    property bool watched: false           // the phone is open
    property bool near: false              // the tile's panel is open
    property bool busy: false              // not `act.running`: that is still false right after `exec`, and a second one would kill the first
    property string error: ""
    signal answered(string text)
    signal finished(bool ok)

    property int turn: 0                   // an answer that is older than the last action does not count
    property int askedAt: 0

    function t(english, vietnamese) { return SettingsService.get("system.language") !== "en" ? vietnamese : english }

    function refresh() {
        if (query.running || busy)
            return
        askedAt = turn
        query.running = true
    }
    // The answers of the commands in `ask`, which prints ___ between them; "" for those that are missing.
    function parts(text, count) {
        const p = text.split("___\n")
        return Array.from({ length: count }, (_, i) => p[i] ?? "")
    }
    function refreshSoon() { soon.restart() }

    // `argv` runs next; `seconds` 0 lets it take its time (one that may ask for a password).
    // Pressed again meanwhile: the last wish waits its turn, the ones between are dropped.
    property var waiting: null
    function run(argv, seconds) {
        turn++
        const command = seconds > 0 ? ["timeout", String(seconds)].concat(argv) : ["env"].concat(argv)     // through env, a program that is not there also ends
        if (busy) {
            waiting = command
            return
        }
        error = ""
        busy = true
        act.exec(command)
    }

    onWatchedChanged: if (watched) refresh(); else error = ""
    onNearChanged: if (near) refresh()

    Timer { interval: 5000; repeat: true; running: root.watched && root.near; onTriggered: root.refresh() }
    Timer { id: soon; interval: 400; onTriggered: root.refresh() }

    Process {
        id: query
        command: ["sh", "-c", root.ask]
        stdout: StdioCollector {
            onStreamFinished: root.askedAt === root.turn ? root.answered(text) : root.refreshSoon()
        }
    }

    Process {
        id: act
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            if (root.waiting) {
                const next = root.waiting
                root.waiting = null
                act.exec(next)
                return
            }
            root.busy = false
            if (code === 124)
                root.error = root.t("It does not answer", "Không trả lời")
            else if (code !== 0)
                root.error = complaint.text.replace(/\x1b\[[0-9;]*m/g, "").trim().split("\n").pop().slice(0, 120) || root.t("It did not work", "Không được")
            root.finished(code === 0)
            root.refreshSoon()
        }
    }
}
