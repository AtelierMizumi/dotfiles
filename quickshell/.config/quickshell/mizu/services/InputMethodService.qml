pragma Singleton
import QtQuick
import Quickshell
import "ToggleParse.js" as P

// The typing language: the input methods of fcitx5's first group. fcitx5 keeps one per window (ShareInputState=No), and
// while the phone is up the phone has the keyboard. So `current` is asked for in the moment it opens, and what was chosen
// is given once more to the window that gets the keyboard back (`settle`).
Singleton {
    id: root

    property bool watched: false
    readonly property bool available: running && methods.length > 1
    property alias busy: tool.busy
    property alias error: tool.error

    property bool running: false
    property var methods: []
    property string current: ""
    property string chosen: ""

    function language(id) { return P.language(id) }
    function refresh() { tool.refresh() }
    function use(id) {
        if (!methods.includes(id))
            return
        current = id
        chosen = id
        tool.run(["fcitx5-remote", "-s", id], 3)
    }
    function next() { use(methods[(methods.indexOf(current) + 1) % methods.length]) }

    onWatchedChanged: {
        if (watched) {
            chosen = ""
            refresh()
        } else if (chosen !== "") {
            settle.restart()
        }
    }
    Timer { id: settle; interval: 450; onTriggered: tool.run(["fcitx5-remote", "-s", root.chosen], 3) }

    ToggleTool {
        id: tool
        ask: "timeout 3 fcitx5-remote -n 2>/dev/null; echo ___; cat \"${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile\" 2>/dev/null"
        onAnswered: text => {
            const [name, profile] = tool.parts(text, 2), now = P.fcitx(name)
            root.running = now !== ""
            root.methods = P.inputMethods(profile)
            if (root.chosen === "")
                root.current = now
        }
    }
}
