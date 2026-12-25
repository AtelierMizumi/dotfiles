pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// For the tests of the glass bar: where everything stands, and made-up data to shake it with. Made-up data and opening an
// island by name only work in the nested test shell (MIZU_DEV_STATE).
//
//   ipc call barprobe geometry      every rect of every bar, one JSON line
//   ipc call barprobe feed '{"cpu": 7, "down": 12345, "title": "..."}'
//   ipc call barprobe grow right    left | center | right | none
Singleton {
    id: root

    readonly property bool dev: (Quickshell.env("MIZU_DEV_STATE") || "") !== ""
    property var fake: ({})
    property var bars: []

    function add(bar) { root.bars = root.bars.concat([bar]) }
    function remove(bar) { root.bars = root.bars.filter(b => b !== bar) }

    IpcHandler {
        target: "barprobe"
        function geometry(): string { return JSON.stringify(root.bars.map(b => b.geometry())) }
        function feed(json: string): string {
            if (!root.dev)
                return "only in the test shell"
            root.fake = Object.assign({}, root.fake, JSON.parse(json))
            return "ok"
        }
        function notice(json: string): string {
            if (!root.dev)
                return "only in the test shell"
            for (const b of root.bars)
                b.present(JSON.parse(json))
            return "ok"
        }
        function grow(side: string): string {
            if (!root.dev)
                return "only in the test shell"
            for (const b of root.bars)
                b.openSide = side === "none" ? "" : side
            return "ok"
        }
    }
}
