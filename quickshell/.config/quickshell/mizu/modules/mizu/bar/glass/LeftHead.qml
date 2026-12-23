import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass

// Workspaces, the window in front, and four tray icons. A click on the name opens the list of windows.
Item {
    id: root
    required property var bar
    readonly property var marks: ({ spaces: spaces, name: name, tray: tray })

    // ===== workspaces: still dots, and one pill that slides over them =====
    readonly property int count: Math.max(1, Math.min(10, Math.round(Number(SettingsService.get("bar.workspaceCount")) || 5)))
    readonly property int active: BarProbe.fake.workspace ?? Compositor.activeOn(root.bar.screenName)
    readonly property var occupied: Compositor.occupiedOn(root.bar.screenName)
    Item {
        id: spaces
        visible: root.bar.shows("workspaces")
        x: 14
        width: visible ? root.count * 16 : 0
        height: parent.height

        Repeater {
            model: root.count
            Item {
                required property int index
                x: index * 16
                width: 16
                height: parent.height
                Rectangle {
                    anchors.centerIn: parent
                    width: 8; height: 8; radius: 4
                    color: Glass.ink
                    opacity: root.occupied.includes(index + 1) ? 0.62 : 0.30
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Compositor.focusWorkspace(root.bar.screenName, index + 1)
                }
            }
        }
        // Beyond the last dot the pill waits on it: there is no place for more.
        Rectangle {
            x: (Math.max(1, Math.min(root.count, root.active)) - 1) * 16 - 2
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 8; radius: 4
            color: Glass.active
            Behavior on x { enabled: !Glass.reduced; NumberAnimation { duration: Glass.openMs / 2; easing.type: Easing.OutBack; easing.overshoot: Glass.overshoot } }
        }
    }

    // ===== the window in front =====
    HeadButton {
        id: name
        visible: root.bar.shows("activeWindow")
        name: Glass.t("Open windows", "Các cửa sổ đang mở")
        x: spaces.x + spaces.width + 4
        width: root.width - x - tray.width - 8
        lit: root.bar.openSide === "left"
        onTapped: root.bar.toggle("left")
        Slot {
            anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
            text: BarProbe.fake.window ?? root.bar.windowName
            fades: true
        }
    }

    // ===== tray: four places, two on a small screen, and one for the rest =====
    readonly property int places: root.bar.places.wide ? 4 : 2
    readonly property var trayItems: BarProbe.fake.tray ? Array.from({ length: BarProbe.fake.tray }, () => null)
        : [...root.bar.traySource.pinnedItems, ...root.bar.traySource.unpinnedItems]
    Item {
        id: tray
        visible: root.bar.shows("tray")
        anchors { right: parent.right; rightMargin: 8 }
        width: visible ? (root.places + 1) * 26 : 0
        height: parent.height

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            layoutDirection: Qt.RightToLeft
            HeadButton {
                visible: root.trayItems.length > root.places
                name: Glass.t("All tray icons", "Tất cả biểu tượng khay")
                width: 26
                height: 26
                onTapped: root.bar.toggle("left")
                GlassText { anchors.centerIn: parent; text: "+" + Math.min(9, root.trayItems.length - root.places); size: Glass.textSmall; digits: true }
            }
            Repeater {
                model: root.trayItems.slice(0, root.places)
                TrayIcon { required property var modelData; item: modelData; bar: root.bar }
            }
        }
    }
}
