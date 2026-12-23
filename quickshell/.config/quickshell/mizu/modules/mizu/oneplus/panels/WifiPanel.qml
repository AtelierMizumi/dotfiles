import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Wi-Fi toggle, scan, password entry, connect/disconnect, copy SSID and settings.
SidePage {
    id: root

    title: OneLook.t("Wi-Fi", "Wi-Fi")
    keys: [
        { icon: "refresh", name: OneLook.t("Scan", "Quét lại"), run: () => { root.searched = true; root.source.scanWifi(true, true) } },
        { icon: "settings", name: OneLook.t("Settings", "Cài đặt"), run: () => root.source.openNetworkSettings() },
        { icon: "wifi", name: OneLook.t("Wi-Fi", "Wi-Fi"), on: () => root.source.networkOn, run: () => root.source.toggleNetwork() }
    ]

    property bool searched: false
    property string pickingSsid: ""
    property string password: ""

    Component.onCompleted: {
        root.source.networkDialogOpen = true
        root.searched = true
        root.source.scanWifi(false, false)
    }
    Component.onDestruction: root.source.networkDialogOpen = false

    GlassText {
        visible: root.source.wifiConnectError !== ""
        width: 316
        wrapMode: Text.Wrap
        color: Glass.red
        size: Glass.textSmall
        text: root.source.wifiConnectError
    }
    Column {
        visible: root.pickingSsid !== ""
        width: 316
        spacing: 8
        SideLabel { text: OneLook.t("Password for ", "Mật khẩu cho ") + root.pickingSsid }
        SideField {
            id: passField
            secret: true
            placeholder: OneLook.t("Wi-Fi password", "Mật khẩu Wi-Fi")
            text: root.password
            onTextChanged: root.password = text
            onAccepted: {
                root.source.connectWifi(root.pickingSsid, root.password)
                root.pickingSsid = ""
                root.password = ""
            }
        }
        Row {
            width: 316
            spacing: 8
            GlassRow {
                width: 154
                kind: "action"
                icon: "close"
                title: OneLook.t("Cancel", "Huỷ")
                onTapped: { root.pickingSsid = ""; root.password = "" }
            }
            GlassRow {
                width: 154
                kind: "action"
                icon: "check"
                title: OneLook.t("Connect", "Kết nối")
                on: true
                onTapped: {
                    root.source.connectWifi(root.pickingSsid, root.password)
                    root.pickingSsid = ""
                    root.password = ""
                }
            }
        }
        SideGap { }
    }
    SideList {
        rows: 5
        keys: root.source.wifiNetworks.map(n => n.ssid).join("\n")
        empty: root.source.wifiScanning ? OneLook.t("Scanning…", "Đang quét…") : (root.searched ? OneLook.t("No networks found", "Không thấy mạng nào") : "")
        row: GlassRow {
            property string key: ""
            readonly property var net: root.source.wifiNetworks.find(n => n.ssid === key) ?? {}
            objectName: "wifi:" + key
            width: 316
            kind: "choice"
            icon: net.connected ? "wifi" : (net.secured ? "wifi_password" : "wifi_2_bar")
            title: net.ssid ?? key
            detail: root.source.wifiConnectingSsid === key ? OneLook.t("Connecting…", "Đang kết nối…") : (net.connected ? OneLook.t("Connected · hold to copy", "Đã nối · giữ để chép") : (net.signal ?? "") + "%")
            on: !!net.connected
            onHeld: root.side.copy(key)
            onTapped: {
                if (net.connected) {
                    root.source.disconnectWifi(key)
                } else if (net.secured) {
                    root.pickingSsid = key
                    root.password = ""
                    passField.focusInput()
                } else {
                    root.source.connectWifi(key, "")
                }
            }
        }
    }
}
