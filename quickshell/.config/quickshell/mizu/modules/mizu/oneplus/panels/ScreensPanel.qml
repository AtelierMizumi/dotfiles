import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Display layout (extend, mirror, laptop only, external only) and per-monitor brightness.
SidePage {
    id: root

    title: OneLook.t("Displays", "Màn hình")
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => DisplayModeService.refresh() }]
    Component.onCompleted: DisplayModeService.near = true
    Component.onDestruction: DisplayModeService.near = false

    readonly property var modes: [
        { id: "extend", icon: "desktop_windows", title: OneLook.t("Extend", "Mở rộng"), detail: OneLook.t("Use both screens", "Dùng cả hai màn"), show: DisplayModeService.connected },
        { id: "mirror", icon: "screen_share", title: OneLook.t("Mirror", "Phản chiếu"), detail: OneLook.t("Same picture on both", "Giống nhau hai màn"), show: DisplayModeService.connected && DisplayModeService.canMirror },
        { id: "second", icon: "monitor", title: OneLook.t("External only", "Chỉ màn ngoài"), detail: OneLook.t("Turn laptop panel off", "Tắt màn laptop"), show: DisplayModeService.connected },
        { id: "pc", icon: "laptop", title: OneLook.t("Laptop only", "Chỉ laptop"), detail: OneLook.t("Built-in screen only", "Chỉ dùng màn chính"), show: true }
    ].filter(m => m.show)

    Repeater {
        model: root.modes
        GlassRow {
            required property var modelData
            objectName: "display:" + modelData.id
            width: 316
            kind: "choice"
            icon: modelData.icon
            title: modelData.title
            detail: DisplayModeService.error !== "" && on ? DisplayModeService.error : modelData.detail
            on: DisplayModeService.mode === modelData.id
            onTapped: DisplayModeService.use(modelData.id)
        }
    }
    readonly property string monitorKeys: root.source.brightnessMonitors.map(m => m.name).join("\n")

    SideGap { visible: root.monitorKeys !== "" }
    SideLabel { visible: root.monitorKeys !== ""; text: OneLook.t("Brightness", "Độ sáng") }
    GlassRow {
        visible: root.source.brightnessMonitors.length > 1
        objectName: "display:brightnessScope"
        width: 316
        kind: "switch"
        icon: "sync"
        title: OneLook.t("Sync all screens", "Chỉnh tất cả màn hình")
        detail: on ? OneLook.t("Quick slider adjusts all screens", "Thanh nhanh chỉnh cả 2 màn")
                   : OneLook.t("Quick slider adjusts laptop (eDP) only", "Thanh nhanh chỉ chỉnh màn laptop")
        on: SettingsService.get("brightness.scope") === "all"
        onTapped: SettingsService.set("brightness.scope", on ? "internal" : "all")
    }
    Repeater {
        model: root.monitorKeys === "" ? [] : root.monitorKeys.split("\n")
        GlassSlider {
            id: brightSlider
            required property string modelData
            readonly property var monitor: root.source.brightnessMonitors.find(m => m.name === modelData) ?? null
            width: 316
            icon: "light_mode"
            tone: Glass.amber
            value: monitor ? (monitor.percent ?? 0) : 0
            caption: Math.round(brightSlider.shownValue) + "%"
            onMoved: percent => root.source.setMonitorBrightness(modelData, percent)
        }
    }
}
