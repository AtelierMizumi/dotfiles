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

    // ===== workspaces: dots spaced evenly around an expanding active pill =====
    readonly property int count: Math.max(1, Math.min(10, Math.round(Number(SettingsService.get("bar.workspaceCount")) || 5)))
    readonly property int active: BarProbe.fake.workspace ?? Compositor.activeOn(root.bar.screenName)
    readonly property int shownActive: Math.max(1, Math.min(root.count, root.active))
    readonly property var occupied: Compositor.occupiedOn(root.bar.screenName)
    Row {
        id: spaces
        visible: root.bar.shows("workspaces")
        x: 14
        spacing: 8
        height: parent.height

        Repeater {
            model: root.count
            Item {
                id: slot
                required property int index
                readonly property bool current: index + 1 === root.shownActive
                width: current ? 20 : 8
                height: parent.height
                Behavior on width { enabled: !Glass.reduced; NumberAnimation { duration: Glass.openMs / 2; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: 8
                    radius: 4
                    color: slot.current ? Glass.active : Glass.ink
                    opacity: slot.current ? 1 : (root.occupied.includes(slot.index + 1) ? 0.62 : 0.30)
                    Behavior on color { enabled: !Glass.reduced; ColorAnimation { duration: Glass.openMs / 2 } }
                    Behavior on opacity { enabled: !Glass.reduced; NumberAnimation { duration: Glass.openMs / 2 } }
                }
                MouseArea {
                    anchors { fill: parent; leftMargin: -4; rightMargin: -4 }
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Compositor.focusWorkspace(root.bar.screenName, slot.index + 1)
                }
            }
        }
    }

    // ===== the window in front =====
    HeadButton {
        id: name
        visible: root.bar.shows("activeWindow")
        name: Glass.t("Open windows", "Các cửa sổ đang mở")
        x: spaces.x + spaces.width + 10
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
