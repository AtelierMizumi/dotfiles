import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Screen capture: region, window, or full screen.
SidePage {
    id: root

    title: OneLook.t("Capture", "Chụp màn hình")

    GlassRow {
        objectName: "capture:region"
        width: 316
        kind: "action"
        icon: "crop"
        title: OneLook.t("Region", "Vùng chọn")
        detail: OneLook.t("Drag to select", "Kéo để chọn vùng")
        onTapped: { root.side.hide(); root.phone.snip() }
    }
    GlassRow {
        objectName: "capture:window"
        width: 316
        kind: "action"
        icon: "web_asset"
        title: OneLook.t("Window", "Cửa sổ")
        detail: OneLook.t("Capture active window", "Chụp cửa sổ đang mở")
        onTapped: { root.side.hide(); root.phone.close(); root.source.runTileAction("screenShotWindow") }
    }
    GlassRow {
        objectName: "capture:screen"
        width: 316
        kind: "action"
        icon: "screenshot_monitor"
        title: OneLook.t("Screen", "Toàn màn")
        detail: OneLook.t("Capture entire screen", "Chụp toàn màn hình")
        onTapped: { root.side.hide(); root.phone.close(); root.source.runTileAction("screenShot") }
    }
}
