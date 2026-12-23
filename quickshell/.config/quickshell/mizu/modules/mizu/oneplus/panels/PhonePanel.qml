import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Remote control for the owner's real OnePlus 13 (Way 1: borderless scrcpy 5.1 + VA-API).
SidePage {
    id: root

    title: "OnePlus 13"
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => PhoneLinkService.refresh() }]
    property string wifiTab: "connect"     // "connect" | "pair"
    Component.onCompleted: PhoneLinkService.near = true
    Component.onDestruction: PhoneLinkService.near = false

    readonly property string linkDetail: {
        if (PhoneLinkService.pairing)
            return OneLook.t("Working…", "Đang xử lý…")
        if (PhoneLinkService.error !== "")
            return PhoneLinkService.error
        if (PhoneLinkService.pairMessage === "Paired")
            return OneLook.t("Paired — switch to Connect and enter port", "Đã ghép nối — chuyển qua Kết nối")
        if (PhoneLinkService.state === "unauthorized")
            return OneLook.t("Allow USB debugging on phone", "Hãy bấm cho phép gỡ lỗi USB")
        if (PhoneLinkService.connected)
            return (PhoneLinkService.model || PhoneLinkService.serial) + " · " + (PhoneLinkService.transport === "usb" ? "USB" : "Wi-Fi")
        return OneLook.t("USB or Wi-Fi ADB", "USB hoặc Wi-Fi ADB")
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

    // ===== Connected controls =====
    Column {
        visible: PhoneLinkService.connected || PhoneLinkService.mirroring
        width: 316
        GlassRow {
            objectName: "phone:mirror"
            width: 316
            kind: "switch"
            icon: PhoneLinkService.mirroring ? "cast_connected" : "cast"
            title: PhoneLinkService.mirroring ? OneLook.t("Stop mirroring", "Tắt chiếu màn hình") : OneLook.t("Mirror & control", "Chiếu & điều khiển")
            detail: PhoneLinkService.mirrorInPhone
                ? OneLook.t("Inside the 3D OnePlus frame", "Hiển thị trong khung OnePlus 3D")
                : OneLook.t("Borderless VA-API window", "Cửa sổ riêng không viền")
            enabled: PhoneLinkService.connected || PhoneLinkService.mirroring
            on: PhoneLinkService.mirroring
            onTapped: PhoneLinkService.toggleMirror()
        }
        GlassRow {
            objectName: "phone:mirrorInPhone"
            width: 316
            kind: "switch"
            icon: "smartphone"
            title: OneLook.t("Show inside 3D frame", "Hiển thị trên khung 3D")
            detail: OneLook.t("Use this model as live remote", "Dùng chính model này điều khiển")
            on: PhoneLinkService.mirrorInPhone
            onTapped: PhoneLinkService.setMirrorInPhone(!PhoneLinkService.mirrorInPhone)
        }
        GlassRow {
            objectName: "phone:screenOff"
            width: 316
            kind: "switch"
            icon: PhoneLinkService.screenOff ? "mobile_off" : "brightness_high"
            title: OneLook.t("Keep phone screen off", "Tắt màn hình điện thoại")
            detail: OneLook.t("Control while dark", "Vẫn điều khiển khi màn tối")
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
        GlassRow {
            objectName: "phone:app:settings"
            width: 316
            enabled: PhoneLinkService.connected
            kind: "action"
            icon: "settings"
            title: OneLook.t("Settings (virtual display)", "Cài đặt (màn ảo)")
            detail: OneLook.t("Without waking main screen", "Không đánh thức màn chính")
            onTapped: PhoneLinkService.openApp("com.android.settings")
        }
        GlassRow {
            visible: PhoneLinkService.transport === "wifi"
            objectName: "phone:disconnect"
            width: 316
            kind: "action"
            icon: "link_off"
            title: OneLook.t("Disconnect Wi-Fi ADB", "Ngắt Wi-Fi ADB")
            detail: PhoneLinkService.serial
            onTapped: PhoneLinkService.disconnectWireless()
        }
    }

    // ===== Wireless ADB (only when not connected) =====
    Column {
        visible: !PhoneLinkService.connected
        width: 316
        spacing: 6
        SideGap { }
        Row {
            width: 316
            spacing: 8
            GlassRow {
                objectName: "phone:tabConnect"
                width: 154
                implicitHeight: 40
                kind: "choice"
                icon: "link"
                title: OneLook.t("Connect", "Kết nối")
                on: root.wifiTab === "connect"
                onTapped: root.wifiTab = "connect"
            }
            GlassRow {
                objectName: "phone:tabPair"
                width: 154
                implicitHeight: 40
                kind: "choice"
                icon: "phonelink_setup"
                title: OneLook.t("Pair", "Ghép nối")
                on: root.wifiTab === "pair"
                onTapped: root.wifiTab = "pair"
            }
        }
        SideField {
            id: connectAddr
            visible: root.wifiTab === "connect"
            objectName: "phone:connectAddr"
            placeholder: OneLook.t("IP:Port (e.g. 192.168.1.4:45187)", "IP:Port (vd 192.168.1.4:45187)")
            onAccepted: PhoneLinkService.connectWireless(connectAddr.text)
        }
        GlassRow {
            visible: root.wifiTab === "connect"
            objectName: "phone:connect"
            width: 316
            implicitHeight: 44
            kind: "action"
            icon: "wifi_tethering"
            title: OneLook.t("Connect Wi-Fi ADB", "Kết nối Wi-Fi ADB")
            enabled: !PhoneLinkService.pairing && connectAddr.text.trim() !== ""
            onTapped: PhoneLinkService.connectWireless(connectAddr.text)
        }
        SideField {
            id: pairAddr
            visible: root.wifiTab === "pair"
            objectName: "phone:pairAddr"
            placeholder: OneLook.t("Pair IP:Port (e.g. 192.168.1.4:37123)", "IP:Port ghép nối")
        }
        SideField {
            id: pairCode
            visible: root.wifiTab === "pair"
            objectName: "phone:pairCode"
            placeholder: OneLook.t("6-digit code", "Mã 6 số")
            onAccepted: PhoneLinkService.pairWireless(pairAddr.text, pairCode.text)
        }
        GlassRow {
            visible: root.wifiTab === "pair"
            objectName: "phone:pair"
            width: 316
            implicitHeight: 44
            kind: "action"
            icon: "phonelink_setup"
            title: OneLook.t("Pair device", "Ghép nối thiết bị")
            enabled: !PhoneLinkService.pairing && pairAddr.text.trim() !== "" && pairCode.text.trim() !== ""
            onTapped: PhoneLinkService.pairWireless(pairAddr.text, pairCode.text)
        }
    }
}
