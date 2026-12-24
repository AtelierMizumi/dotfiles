import QtQuick
import Quickshell.Widgets
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Pages of twelve pictures to choose from. `items`: [{ id, picture, title, second, mark, busy }]; the grid keeps its size
// from page to page.
Item {
    id: root
    property var items: []
    property string current: ""
    property bool named: false
    property string empty: ""
    signal picked(string id)

    readonly property int perPage: 12
    readonly property int pages: Math.max(1, Math.ceil(items.length / perPage))
    property int page: 0
    readonly property int cellW: Math.floor((width - 26 - 3 * 12) / 4)
    readonly property int pictureH: Math.round(cellW * 9 / 16)
    readonly property int cellH: pictureH + (named ? 48 : 0)
    onPagesChanged: page = Math.min(page, pages - 1)
    function show(id) { const i = items.findIndex(e => e.id === id); if (i >= 0) page = Math.floor(i / perPage) }
    readonly property int rows: Math.max(1, Math.min(3, Math.ceil(items.length / 4)))      // the same on every page
    implicitHeight: rows * (cellH + 12) + (pages > 1 ? 52 : 0)

    Repeater {
        model: root.items.slice(root.page * root.perPage, (root.page + 1) * root.perPage)
        Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: modelData.id === root.current
            x: 13 + (index % 4) * (root.cellW + 12)
            y: Math.floor(index / 4) * (root.cellH + 12)
            width: root.cellW; height: root.cellH
            scale: press.down ? (1 + Glass.pressed) / 2 : 1
            Behavior on scale { Bounce { down: press.down } }
            ClippingRectangle {
                width: parent.width; height: root.pictureH
                radius: 16
                color: Glass.fill
                Image {
                    anchors.fill: parent
                    source: cell.modelData.picture
                    sourceSize { width: root.cellW * 1.5; height: root.pictureH * 1.5 }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: cell.modelData.away ? 0.5 : 1
                }
                Rectangle { anchors.fill: parent; color: Glass.fill; visible: press.containsMouse }
                Rectangle {
                    visible: cell.on || cell.modelData.away === true
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 28; height: 28; radius: 14
                    color: cell.on ? Glass.active : Glass.tintDeep
                    GlassIcon { anchors.centerIn: parent; name: cell.on ? "check" : (cell.modelData.busy ? "downloading" : "download"); size: 20; color: cell.on ? Glass.blue : Glass.ink }
                }
            }
            GlassText { visible: root.named; x: 2; y: root.pictureH + 5; width: parent.width - 4; text: cell.modelData.title ?? ""; strong: true }
            GlassText { visible: root.named; x: 2; y: root.pictureH + 24; width: parent.width - 4; text: cell.modelData.second ?? ""; size: Glass.textSmall; soft: true }
            FocusMark { shown: press.activeFocus; radius: 20 }
            PressArea {
                id: press
                anchors.fill: parent
                holds: false
                cursorShape: Qt.PointingHandCursor
                onTapped: root.picked(cell.modelData.id)
                Accessible.role: Accessible.Button
                Accessible.name: cell.modelData.title ?? ""
            }
        }
    }
    GlassText { visible: root.items.length === 0; anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(root.cellH / 2); text: root.empty; soft: true }

    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
        visible: root.pages > 1
        spacing: 10
        OneKey { width: 40; height: 40; icon: "chevron_left"; name: Glass.t("Back", "Trang trước"); enabled: root.page > 0; onTapped: root.page-- }
        GlassText { width: 80; height: 40; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: (root.page + 1) + " / " + root.pages; digits: true }
        OneKey { width: 40; height: 40; icon: "chevron_right"; name: Glass.t("On", "Trang sau"); enabled: root.page < root.pages - 1; onTapped: root.page++ }
    }
}
