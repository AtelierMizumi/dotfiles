import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Live2D wallpaper controls: power, lock placement, touch tips, gaze follow.
SidePage {
    id: root

    title: OneLook.t("Live2D", "Live2D")

    // The service speaks English.
    function say(text) {
        if (!OneLook.vi)
            return text
        const known = [["Stopped", "Đang tắt"], ["Starting", "Đang bật"], ["Stopping", "Đang tắt dần"], ["Preparing", "Đang chuẩn bị"], ["Downloading", "Đang tải nhân vật"], ["Download failed", "Tải không được"], ["Failed to download", "Tải không được"], ["Failed to start", "Không bật được"]]
        const hit = known.find(k => text.startsWith(k[0]))
        return hit ? hit[1] : text
    }

    GlassRow {
        objectName: "l2d:power"
        width: 316
        kind: "switch"
        icon: "auto_awesome"
        title: OneLook.t("Live2D wallpaper", "Hình nền Live2D")
        detail: L2dService.running ? L2dService.currentModel : root.say(L2dService.statusText)
        on: L2dService.running
        onTapped: L2dService.toggle()
    }
    GlassRow {
        objectName: "l2d:lock"
        width: 316
        kind: "switch"
        icon: L2dService.placementLocked ? "lock" : "lock_open"
        title: OneLook.t("Lock position", "Khoá vị trí")
        detail: L2dService.placementLocked ? OneLook.t("Cannot be dragged", "Không thể kéo") : OneLook.t("Drag to reposition", "Kéo để đổi chỗ")
        on: L2dService.placementLocked
        onTapped: L2dService.togglePlacementLocked()
    }
    GlassRow {
        objectName: "l2d:tips"
        width: 316
        kind: "switch"
        icon: "touch_app"
        title: OneLook.t("Touch points", "Điểm chạm")
        detail: L2dService.tips ? OneLook.t("Shown on screen", "Đang hiện vùng chạm") : OneLook.t("Hidden", "Đang ẩn")
        on: L2dService.tips
        onTapped: L2dService.toggleTips()
    }
    GlassRow {
        objectName: "l2d:gaze"
        width: 316
        kind: "switch"
        icon: "visibility"
        title: OneLook.t("Follow cursor", "Nhìn theo chuột")
        on: L2dService.gaze
        onTapped: L2dService.toggleGaze()
    }
}
