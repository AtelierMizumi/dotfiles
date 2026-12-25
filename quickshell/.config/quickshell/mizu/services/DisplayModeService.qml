pragma Singleton
import QtQuick
import Quickshell
import "ToggleParse.js" as P

// Which screens show what, through niri-display-mode: "pc" (laptop only), "extend", "mirror" or "second".
Singleton {
    id: root

    property alias watched: tool.watched
    property alias near: tool.near
    property bool available: false
    property alias busy: tool.busy
    property alias error: tool.error

    property string mode: ""
    property string laptop: ""
    property var outside: []               // [{ name, title }]: plugged in, switched on or not
    property bool canMirror: false
    readonly property bool connected: outside.length > 0
    readonly property string script: Quickshell.env("HOME") + "/.config/niri/scripts/niri-display-mode"

    function title(name) { return outside.find(o => o.name === name)?.title ?? tool.t("Laptop", "Laptop") }
    function refresh() { tool.refresh() }
    function use(id) {
        if (!["pc", "extend", "mirror", "second"].includes(id) || (id !== "pc" && !connected))
            return
        mode = id
        tool.run([script, id], 15)
    }

    ToggleTool {
        id: tool
        ask: "[ -x \"$HOME/.config/niri/scripts/niri-display-mode\" ] && echo there; echo ___; command -v wl-mirror >/dev/null && echo can; pgrep -x wl-mirror >/dev/null && echo mirrored; echo ___; timeout 3 niri msg --json outputs 2>/dev/null"
        onAnswered: text => {
            const [there, mirror, outputs] = tool.parts(text, 3), d = P.displays(outputs, mirror.includes("mirrored"))
            root.available = there.includes("there")
            root.canMirror = mirror.includes("can")
            root.mode = d.mode
            root.laptop = d.laptop
            if (JSON.stringify(d.outside) !== JSON.stringify(root.outside))
                root.outside = d.outside
        }
    }
}
