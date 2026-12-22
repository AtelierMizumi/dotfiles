import QtQuick
import qs.services
import qs.modules.common.widgets

// The power menu. What ends the session asks for a second tap (or Enter); Up and Down choose.
Item {
    id: root

    required property var phone
    property bool active: false
    property int pick: -1
    property int asked: -1

    readonly property var source: phone.source
    readonly property var rows: [
        { icon: "power_settings_new", name: OneLook.t("Shut down", "Tắt máy"), sure: true, red: true, run: () => source.powerOff() },
        { icon: "restart_alt", name: OneLook.t("Restart", "Khởi động lại"), sure: true, run: () => source.reboot() },
        { icon: "bedtime", name: OneLook.t("Sleep", "Ngủ"), run: () => source.sleep() },
        { icon: "lock", name: OneLook.t("Lock", "Khoá"), run: () => source.lock() },
        { icon: "logout", name: OneLook.t("Log out", "Đăng xuất"), sure: true, run: () => source.logout() },
        { icon: "hotel", name: OneLook.t("Hibernate", "Ngủ đông"), sure: true, run: () => source.hibernate() },
        { icon: "settings_b_roll", name: OneLook.t("Restart into firmware", "Vào BIOS/UEFI"), sure: true, run: () => source.firmwareReboot() },
        { icon: "monitor_heart", name: OneLook.t("System monitor", "Giám sát hệ thống"), run: () => source.openSystemMonitor() }
    ]

    function move(by) { pick = pick < 0 ? (by > 0 ? 0 : rows.length - 1) : (pick + by + rows.length) % rows.length; asked = -1 }
    function enter() { if (pick >= 0) press(pick) }
    function press(i) {
        const row = rows[i]
        if (row.sure && asked !== i) {
            asked = i
            pick = i
            return
        }
        phone.close()
        row.run()
    }

    onActiveChanged: {
        PowerBusyService.watching = active
        pick = -1
        asked = -1
    }
    Component.onDestruction: PowerBusyService.watching = false

    Column {
        anchors.centerIn: parent
        spacing: 12

        Repeater {
            model: root.rows

            OneGlass {
                id: row

                required property var modelData
                required property int index
                readonly property bool asking: root.asked === index

                width: 300
                height: 66
                radius: 33
                color: asking ? OneLook.stop : root.pick === index ? Qt.rgba(1, 1, 1, 0.30) : OneLook.glass
                onTapped: root.press(index)

                Rectangle {
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    height: 48
                    radius: 24
                    color: row.modelData.red ? OneLook.stop : Qt.rgba(1, 1, 1, 0.22)
                    MaterialIcon { anchors.centerIn: parent; name: row.modelData.icon; size: 25; fill: 1; color: OneLook.ink }
                }
                Column {
                    x: 74
                    width: 210
                    anchors.verticalCenter: parent.verticalCenter
                    OneText { width: parent.width; text: row.modelData.name; size: 17; strong: true }
                    OneText {
                        width: parent.width
                        visible: text !== ""
                        size: 13
                        color: OneLook.inkSoft
                        text: row.asking ? OneLook.t("Tap again", "Chạm lần nữa") : row.index < 2 && PowerBusyService.busy ? "⚠ " + PowerBusyService.note : ""
                    }
                }
            }
        }
    }
}
