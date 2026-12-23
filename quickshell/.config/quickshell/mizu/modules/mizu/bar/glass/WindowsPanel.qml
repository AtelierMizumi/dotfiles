import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass

// Every open window, by workspace, and the whole tray. How many rows fit is settled when the panel opens; more than that
// scroll.
Item {
    id: root
    required property var bar
    property int rows: 1
    property int trayRows: 0
    property var windows: []
    readonly property var trayItems: [...root.bar.traySource.pinnedItems, ...root.bar.traySource.unpinnedItems]
    implicitHeight: 12 + root.rows * 48 + (root.trayRows > 0 ? 14 + root.trayRows * 38 : 0) + 12

    function prepare() {
        root.rows = Math.max(1, Math.min(8, ToplevelManager.toplevels.values.length))
        root.trayRows = root.bar.shows("tray") ? Math.min(3, Math.ceil(root.trayItems.length / 9)) : 0
        look.running = true
    }

    Process {
        id: look
        command: ["niri", "msg", "--json", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = []
                try { list = JSON.parse(text) } catch (e) { return }
                const spaces = {}
                for (const w of Compositor.workspaces)
                    spaces[w.id] = w
                const place = w => {
                    const s = spaces[w.workspace_id]
                    return [s && s.output === root.bar.screenName ? 0 : 1, s ? s.idx : 99, w.layout?.pos_in_scrolling_layout?.[0] ?? 99, w.id]
                }
                root.windows = list.map(w => ({ id: w.id, title: w.title || "", app: root.bar.appName(w.app_id || ""), appId: w.app_id || "", focused: w.is_focused,
                                                space: spaces[w.workspace_id]?.idx ?? 0, here: spaces[w.workspace_id]?.output === root.bar.screenName, key: place(w) }))
                    .sort((a, b) => a.key[0] - b.key[0] || a.key[1] - b.key[1] || a.key[2] - b.key[2] || a.key[3] - b.key[3])
            }
        }
    }

    ListView {
        x: 10; y: 6
        width: parent.width - 20
        height: root.rows * 48
        clip: true
        model: root.windows
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: entry
            required property var modelData
            width: ListView.view.width
            height: 48
            Rectangle { anchors { fill: parent; topMargin: 1; bottomMargin: 1 } radius: Glass.radiusRow; color: entry.modelData.focused ? Glass.active : (press.containsMouse ? Glass.fill : "transparent") }
            IconImage {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 26
                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(entry.modelData.appId)?.icon ?? entry.modelData.appId, "application-x-executable")
            }
            Column {
                anchors { left: parent.left; leftMargin: 50; right: number.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                GlassText { width: parent.width; text: entry.modelData.app; strong: true; color: entry.modelData.focused ? Glass.activeInk : Glass.ink }
                GlassText { width: parent.width; text: entry.modelData.title; size: Glass.textSmall; color: entry.modelData.focused ? Glass.activeSoft : Glass.inkSoft; visible: text !== "" && text !== entry.modelData.app }
            }
            GlassText { id: number; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: (entry.modelData.here ? "" : Glass.t("other screen ", "màn kia ")) + entry.modelData.space; size: Glass.textSmall; digits: true; color: entry.modelData.focused ? Glass.activeSoft : Glass.inkSoft }
            PressArea {
                id: press
                anchors.fill: parent
                holds: false
                cursorShape: Qt.PointingHandCursor
                onTapped: { Compositor.action("focus-window", "--id", String(entry.modelData.id)); root.bar.openSide = "" }
                onWheel: wheel => wheel.accepted = false
                Accessible.role: Accessible.Button
                Accessible.name: entry.modelData.app + " " + entry.modelData.title
            }
        }
    }

    Grid {
        visible: root.trayRows > 0
        x: 14; y: 12 + root.rows * 48 + 8
        columns: 9
        Repeater {
            model: root.trayItems.slice(0, root.trayRows * 9)
            Item { required property var modelData; width: 38; height: 38; TrayIcon { anchors.centerIn: parent; item: parent.modelData; bar: root.bar } }
        }
    }
}
