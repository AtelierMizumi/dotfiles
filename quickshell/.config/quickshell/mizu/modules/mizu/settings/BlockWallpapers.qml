import QtQuick
import qs.services
import qs.modules.common.glass

// The pictures of the wallpaper folder.
Column {
    id: root
    spacing: 12
    property string query: ""
    readonly property var files: WallpaperService.files.filter(f => name(f).toLowerCase().includes(query.trim().toLowerCase()))
    function name(path) { return path.slice(path.lastIndexOf("/") + 1) }
    Component.onCompleted: { WallpaperService.loadThumbs(); grid.show(WallpaperService.current) }

    Item { width: 1; height: 1 }
    Item {
        width: root.width
        height: Math.max(42, folders.height)
        SetOptions {
            id: folders
            x: 13; width: parent.width - 330
            wraps: true
            current: WallpaperService.customFolder
            options: [{ id: "", label: Glass.t("All", "Tất cả") }].concat(Array.from(new Set(WallpaperService.folders)).map(f => ({ id: f, label: root.name(f) })))
            onPicked: id => { WallpaperService.setFolder(id); grid.page = 0 }
        }
        GlassField { anchors { right: parent.right; rightMargin: 13 } width: 280; placeholder: Glass.t("Search by file name", "Tìm theo tên ảnh"); onTextChanged: root.query = text; onCancelled: { text = ""; input.focus = false } }
    }
    BlockPictures {
        id: grid
        width: root.width
        items: root.files.map(f => ({ id: f, title: root.name(f), picture: "file://" + (WallpaperService.thumbs[f] ?? f) }))
        current: WallpaperService.current
        empty: root.query !== "" ? Glass.t("No picture by that name", "Không có ảnh nào tên như vậy") : Glass.t("No pictures in this folder", "Thư mục này chưa có ảnh")
        onPicked: id => WallpaperService.setWallpaper(id, "")
    }
}
