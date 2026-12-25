import QtQuick
import Quickshell
import qs.services
import qs.modules.common.glass

// Each output, its real size, and its workspaces: white is the one on it now, a dot means it has windows.
Column {
    id: root
    Repeater {
        model: Quickshell.screens
        Item {
            id: line
            required property var modelData
            readonly property var spaces: Compositor.workspaces.filter(w => w.output === modelData.name).sort((a, b) => a.idx - b.idx)
            width: root.width
            height: 64
            GlassIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: "desktop_windows"; size: 22 }
            Column {
                x: 48; anchors.verticalCenter: parent.verticalCenter
                GlassText { text: line.modelData.name + (line.modelData.name === Compositor.focusedOutput ? Glass.t(", in use", ", đang dùng") : ""); strong: true }
                GlassText {
                    size: Glass.textSmall; soft: true; digits: true
                    text: Math.round(line.modelData.width * line.modelData.devicePixelRatio) + " × " + Math.round(line.modelData.height * line.modelData.devicePixelRatio)
                        + Glass.t(", scale ", ", tỉ lệ ") + Number(line.modelData.devicePixelRatio.toFixed(2))
                }
            }
            Row {
                anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
                spacing: 6
                Repeater {
                    model: line.spaces
                    Rectangle {
                        id: space
                        required property var modelData
                        width: 38; height: 38; radius: 19
                        color: modelData.is_active ? Glass.active : Glass.fill
                        GlassText { anchors.centerIn: parent; text: space.modelData.idx; strong: true; digits: true; color: space.modelData.is_active ? Glass.activeInk : Glass.ink }
                        Rectangle {
                            visible: space.modelData.active_window_id !== null && space.modelData.active_window_id !== undefined
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 30; width: 4; height: 4; radius: 2
                            color: space.modelData.is_active ? Glass.activeInk : Glass.ink
                        }
                    }
                }
            }
        }
    }
}
