import QtQuick
import Quickshell
import qs.modules.common.widgets

// Super+P: which screens show what. Runs niri-display-mode; 1 to 4 or Up, Down and Enter choose.
Item {
    id: root

    required property var phone
    property bool active: false
    property int pick: 0
    readonly property bool second: Quickshell.screens.length > 1
    readonly property var modes: [
        { mode: "pc", icon: "laptop", name: OneLook.t("Laptop only", "Chỉ màn hình laptop"), alone: true },
        { mode: "extend", icon: "desktop_windows", name: OneLook.t("Extend", "Mở rộng") },
        { mode: "mirror", icon: "content_copy", name: OneLook.t("Duplicate", "Nhân đôi") },
        { mode: "second", icon: "tv", name: OneLook.t("Second screen only", "Chỉ màn hình thứ hai") }
    ]

    function move(by) { pick = (pick + by + modes.length) % modes.length }
    function enter() { press(pick) }
    function press(i) {
        const m = modes[i]
        if (!m || (!m.alone && !second))
            return
        phone.close()
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/niri/scripts/niri-display-mode", m.mode])
    }
    onActiveChanged: pick = 0

    Column {
        anchors.centerIn: parent
        spacing: 14

        OneText { width: 330; horizontalAlignment: Text.AlignHCenter; text: OneLook.t("Screens", "Màn hình"); size: 26; strong: true }
        OneText {
            width: 330
            horizontalAlignment: Text.AlignHCenter
            color: OneLook.inkSoft
            text: root.second ? Quickshell.screens.map(s => s.name).join("  ·  ") : OneLook.t("Only one screen is connected", "Chỉ có một màn hình đang nối")
        }
        Item { width: 1; height: 8 }

        Repeater {
            model: root.modes

            OneGlass {
                id: row
                required property var modelData
                required property int index
                width: 330
                height: 88
                radius: 34
                lively: modelData.alone || root.second
                opacity: lively ? 1 : 0.4
                color: root.pick === index ? OneLook.active : OneLook.glass
                onTapped: root.press(index)
                MaterialIcon { x: 26; anchors.verticalCenter: parent.verticalCenter; name: row.modelData.icon; size: 32; fill: 1; color: OneLook.ink }
                OneText { x: 78; width: 230; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name; size: 18; strong: true }
            }
        }
    }
}
