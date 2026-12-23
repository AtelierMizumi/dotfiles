import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Waydroid session controls. Stopping asks once for 5 s and names the open windows.
SidePage {
    id: root

    title: OneLook.t("Waydroid", "Waydroid")
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => WaydroidService.refresh() }]
    Component.onCompleted: WaydroidService.near = true
    Component.onDestruction: WaydroidService.near = false

    property bool asking: false
    Timer { id: resetAsk; interval: 5000; onTriggered: root.asking = false }

    function tryStop() {
        if (!asking) {
            asking = true
            resetAsk.restart()
            return
        }
        resetAsk.stop()
        asking = false
        WaydroidService.stop()
    }

    GlassRow {
        visible: !WaydroidService.running
        objectName: "waydroid:start"
        width: 316
        kind: "action"
        icon: "play_arrow"
        title: OneLook.t("Start session", "Bật Waydroid")
        detail: WaydroidService.error !== "" ? WaydroidService.error : OneLook.t("Boot Android container", "Khởi động Android")
        onTapped: WaydroidService.start()
    }
    GlassRow {
        visible: WaydroidService.running
        objectName: "waydroid:azurlane"
        width: 316
        kind: "action"
        icon: "sports_esports"
        title: "Azur Lane"
        detail: OneLook.t("Open in Waydroid", "Mở trong Waydroid")
        onTapped: WaydroidService.openApp("com.YoStarEN.AzurLane")
    }
    GlassRow {
        visible: WaydroidService.running
        objectName: "waydroid:stop"
        width: 316
        kind: "action"
        danger: root.asking
        icon: root.asking ? "warning" : "stop"
        title: root.asking ? OneLook.t("Close " + WaydroidService.windows.length + " apps and stop?", "Đóng " + WaydroidService.windows.length + " app và dừng?") : OneLook.t("Stop session", "Dừng Waydroid")
        detail: root.asking && WaydroidService.windows.length > 0 ? WaydroidService.windows.join(", ") : (WaydroidService.error !== "" ? WaydroidService.error : OneLook.t("Press again to confirm", "Bấm lần nữa để xác nhận"))
        onTapped: root.tryStop()
    }
}
