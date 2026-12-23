import QtQuick
import QtTest
import Quickshell.Io

// A finger for the nested shell (scripts/dev/phone-lab.sh puts this file into it): presses real mouse buttons on the things
// of the phone that carry an objectName ("tile:vpn", "slider:light", "row:2", ...).
Item {
    id: root

    required property var phone
    readonly property var win: phone.win
    property var held: null

    TestEvent { id: hand }

    function find(name, from) {
        const kids = from.children
        for (let i = kids.length - 1; i >= 0; i--) {
            if (!kids[i].visible)
                continue
            if (kids[i].objectName === name)
                return kids[i]
            const deeper = find(name, kids[i])
            if (deeper)
                return deeper
        }
        return null
    }
    function thing(name) { return find(name, root.win.contentItem) }
    function down(name, button) {
        const item = root.thing(name)
        if (!item)
            return "no " + name
        const y = name.startsWith("tile:") ? Math.min(item.height / 2, 39) : item.height / 2
        root.held = { item: item, button: button, x: item.width / 2, y: y }
        hand.mousePress(item, item.width / 2, y, button, Qt.NoModifier, -1)
        return "down"
    }
    function up(dx, dy) {
        const h = root.held
        if (h && h.item)
            hand.mouseRelease(h.item, h.x + dx, h.y + dy, h.button, Qt.NoModifier, -1)
        root.held = null
    }

    IpcHandler {
        target: "lab"
        function down(name: string): string { return root.down(name, Qt.LeftButton) }
        function up(): void { root.up(0, 0) }
        function drag(dx: int, dy: int): void {
            const h = root.held
            if (h)
                hand.mouseMove(h.item, h.x + dx, h.y + dy, -1, h.button, Qt.NoModifier)
        }
        function drop(dx: int, dy: int): void { root.up(dx, dy) }
        function tap(name: string): string { const r = root.down(name, Qt.LeftButton); root.up(0, 0); return r }
        function right(name: string): string { const r = root.down(name, Qt.RightButton); root.up(0, 0); return r }
        function beside(x: int, y: int): void { hand.mouseClick(root.win.contentItem, x, y, Qt.LeftButton, Qt.NoModifier, -1) }
        function type(text: string): void { for (const c of text) hand.keyClickChar(c, Qt.NoModifier, -1) }
        function key(code: int): void { hand.keyClick(code, Qt.NoModifier, -1) }
        function where(name: string): string {
            const item = root.thing(name)
            if (!item)
                return "none"
            const a = item.mapToItem(null, 0, 0), b = item.mapToItem(null, item.width, item.height)
            return [a.x, a.y, b.x - a.x, b.y - a.y].map(v => +v.toFixed(2)).join(" ")
        }
        function text(name: string): string { const item = root.thing(name); return item ? String(item.text ?? item.title ?? item.label ?? "") : "none" }
        function screenGone(name: string): string { return root.phone.landing ? root.phone.landing(name) : "" }
        function note(title: string, body: string): void { root.phone.source.pretend?.(title, body) }
    }
}
