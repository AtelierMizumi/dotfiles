import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus
import "Skins.js" as Skins

// The Live2D characters: one that is here is put on at once, another is downloaded first.
Column {
    id: root
    spacing: 12
    property string query: ""
    property bool mine: false
    readonly property var skins: Skins.list(L2dService.catalog, L2dService.downloadedModels ?? [], L2dService.currentModel, query, mine)
    Component.onCompleted: { L2dService.ensureCatalogLoaded(); L2dService.refreshDownloaded() }

    Item {
        width: root.width; height: 42
        SetOptions {
            x: 13
            current: root.mine ? "mine" : "all"
            options: [{ id: "all", label: Glass.t("All", "Tất cả") }, { id: "mine", label: Glass.t("Downloaded", "Đã tải") }]
            onPicked: id => { root.mine = id === "mine"; grid.page = 0 }
        }
        Row {
            anchors { right: find.left; rightMargin: 12 }
            spacing: 4
            enabled: L2dService.running
            OneKey { bare: true; width: 42; height: 42; icon: "zoom_out"; name: Glass.t("Smaller", "Thu nhỏ"); onTapped: L2dService.zoomCamera(0.85) }
            OneKey { bare: true; width: 42; height: 42; icon: "zoom_in"; name: Glass.t("Larger", "Phóng to"); onTapped: L2dService.zoomCamera(1.15) }
            OneKey { bare: true; width: 42; height: 42; icon: "center_focus_strong"; name: Glass.t("Back to the middle", "Đưa về giữa"); onTapped: L2dService.resetCamera() }
        }
        GlassField { id: find; anchors { right: parent.right; rightMargin: 13 } width: 280; placeholder: Glass.t("Ship or skin", "Tên tàu hoặc skin"); onTextChanged: { root.query = text; grid.page = 0 } onCancelled: { text = ""; input.focus = false } }
    }
    GlassText {
        visible: L2dService.isDownloading
        x: 13
        text: Glass.t("Downloading ", "Đang tải ") + L2dService.downloadingPrefab + (L2dService.downloadProgress !== "" ? ": " + L2dService.downloadProgress : "")
        size: Glass.textSmall; soft: true
    }
    BlockPictures {
        id: grid
        width: root.width
        named: true
        items: root.skins.map(s => ({ id: s.id, title: s.title, second: s.second, picture: L2dService.previewFor(s.id), away: !s.mine && s.id !== L2dService.currentModel, busy: s.id === L2dService.downloadingPrefab }))
        current: L2dService.currentModel
        empty: Glass.t("No character by that name", "Không có nhân vật nào tên như vậy")
        onPicked: id => {
            if (L2dService.isDownloaded(id))
                L2dService.setModel(id)
            else if (!L2dService.isDownloading)
                L2dService.downloadModel(id, ok => { if (ok) L2dService.setModel(id) })
        }
    }
}
