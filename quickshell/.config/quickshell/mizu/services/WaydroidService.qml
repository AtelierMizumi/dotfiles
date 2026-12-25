pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland
import "ToggleParse.js" as P
import "AppLaunch.js" as Launch

// The Android session. `stop` ends whatever runs in it, a game too: callers ask first and name `windows`.
Singleton {
    id: root

    property alias watched: tool.watched
    property alias near: tool.near
    property bool available: false
    readonly property bool busy: tool.busy || waits > 0
    property alias error: tool.error

    property bool running: false
    property bool frozen: false
    readonly property var windows: ToplevelManager.toplevels.values.filter(w => /^waydroid/i.test(w.appId)).map(w => w.title || "Android")
    property int waits: 0                  // still coming up: ask again so many times

    function refresh() { tool.refresh() }

    // Both stay in the foreground as long as the session lives, so niri starts them, not the shell.
    function spawn(argv) { Quickshell.execDetached(Launch.niriSpawnArgv(argv, Quickshell.env("NIRI_SOCKET")) ?? argv) }
    function start() {
        if (running || busy)
            return
        tool.error = ""
        waits = 12
        spawn(["waydroid", "session", "start"])
    }
    function stop() {
        waits = 0
        tool.run(["waydroid", "session", "stop"], 30)
    }
    function openApp(id) {
        if (!/^[\w.]+$/.test(id))
            return
        if (!running)
            waits = 12
        spawn(["waydroid", "app", "launch", id])
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.waits > 0
        onTriggered: {
            root.waits--
            tool.refresh()
            if (root.waits === 0 && !root.running)
                tool.error = tool.t("Android did not start", "Android không khởi động được")
        }
    }

    ToggleTool {
        id: tool
        ask: "command -v waydroid >/dev/null && timeout 3 waydroid status 2>&1"
        onAnswered: text => {
            const s = P.waydroid(text)
            root.available = s.session !== "missing"
            root.running = s.session === "running"
            root.frozen = s.container === "frozen"
            if (root.running)
                root.waits = 0
        }
    }
}
