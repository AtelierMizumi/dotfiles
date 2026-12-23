import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Remote control for the owner's real OnePlus 13 (Way 1: borderless scrcpy 5.1 + VA-API).
SidePage {
    id: root

    title: "OnePlus 13"
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => PhoneLinkService.refresh() }]
    Component.onCompleted: PhoneLinkService.near = true
    Component.onDestruction: PhoneLinkService.near = false

    readonly property string linkDetail: {
        if (PhoneLinkService.error !== "")
            return PhoneLinkService.error
        if (PhoneLinkService.state === "unauthorized")
            return OneLook.t("Allow USB debugging on phone", "Hãy bấm cho phép gỡ lỗi USB")
        if (PhoneLinkService.connected)
            return (PhoneLinkService.model || PhoneLinkService.serial) + " · " + (PhoneLinkService.transport === "usb" ? "USB" : "Wi-Fi")
        return OneLook.t("Plug in USB or connect Wi-Fi ADB", "Cắm USB hoặc nối Wi-Fi ADB")
    }

    GlassRow {
        objectName: "phone:status"
        width: 316
        kind: "info"
        icon: PhoneLinkService.connected ? "smartphone" : "phonelink_off"
        title: PhoneLinkService.connected ? OneLook.t("Connected", "Đã kết nối") : OneLook.t("Not connected", "Chưa kết nối")
        detail: root.linkDetail
        on: PhoneLinkService.connected
    }
    GlassRow {
        objectName: "phone:mirror"
        width: 316
        kind: "switch"
        icon: PhoneLinkService.mirroring ? "cast_connected" : "cast"
        title: PhoneLinkService.mirroring ? OneLook.t("Stop mirroring", "Tắt chiếu màn hình") : OneLook.t("Mirror & control", "Chiếu & điều khiển")
        detail: OneLook.t("In a window of its own", "Trong một cửa sổ riêng")
        enabled: PhoneLinkService.connected || PhoneLinkService.mirroring
        on: PhoneLinkService.mirroring
        onTapped: PhoneLinkService.toggleMirror()
    }
    GlassRow {
        objectName: "phone:screenOff"
        width: 316
        kind: "switch"
        icon: PhoneLinkService.screenOff ? "mobile_off" : "brightness_high"
        title: OneLook.t("Keep phone screen off", "Tắt màn hình điện thoại")
        detail: OneLook.t("Control while screen stays dark", "Vẫn điều khiển khi màn tối")
        on: PhoneLinkService.screenOff
        onTapped: PhoneLinkService.setScreenOff(!PhoneLinkService.screenOff)
    }
    SideGap { }
    SideLabel { text: OneLook.t("Remote keys", "Phím điều khiển") }
    Row {
        width: 316
        spacing: 8
        enabled: PhoneLinkService.connected
        opacity: enabled ? 1 : 0.4
        OneKey { width: 73; height: 42; icon: "arrow_back"; name: OneLook.t("Back", "Quay lại"); onTapped: PhoneLinkService.sendKey("back") }
        OneKey { width: 73; height: 42; icon: "home"; name: "Home"; onTapped: PhoneLinkService.sendKey("home") }
        OneKey { width: 73; height: 42; icon: "layers"; name: OneLook.t("Recents", "Đa nhiệm"); onTapped: PhoneLinkService.sendKey("recents") }
        OneKey { width: 73; height: 42; icon: "lock"; name: OneLook.t("Lock", "Khoá máy"); onTapped: PhoneLinkService.sendKey("power") }
    }
    SideGap { }
    SideLabel { text: OneLook.t("Floating apps (virtual display)", "App nổi (màn hình ảo)") }
    GlassRow {
        objectName: "phone:app:settings"
        width: 316
        enabled: PhoneLinkService.connected
        kind: "action"
        icon: "settings"
        title: OneLook.t("Settings", "Cài đặt")
        detail: OneLook.t("Opens without waking main screen", "Mở riêng, không đánh thức màn chính")
        onTapped: PhoneLinkService.openApp("com.android.settings")
    }
}
