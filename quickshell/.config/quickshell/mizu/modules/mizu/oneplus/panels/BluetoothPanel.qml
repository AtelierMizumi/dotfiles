import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Bluetooth toggle, scan, connect/disconnect, battery, copy address and settings.
SidePage {
    id: root

    title: OneLook.t("Bluetooth", "Bluetooth")
    keys: [
        { icon: "refresh", name: OneLook.t("Scan", "Quét lại"), run: () => root.source.scanBluetooth(true) },
        { icon: "settings", name: OneLook.t("Settings", "Cài đặt"), run: () => root.source.openBluetoothSettings() },
        { icon: "bluetooth", name: OneLook.t("Bluetooth", "Bluetooth"), on: () => root.source.bluetoothOn, run: () => root.source.toggleBluetooth() }
    ]

    Component.onCompleted: root.source.scanBluetooth(false)

    GlassText {
        visible: root.source.bluetoothConnectError !== ""
        width: 316
        wrapMode: Text.Wrap
        color: Glass.red
        size: Glass.textSmall
        text: root.source.bluetoothConnectError
    }
    SideList {
        rows: 5
        keys: root.source.bluetoothDevices.map(d => d.address).join("\n")
        empty: root.source.bluetoothScanning ? OneLook.t("Scanning…", "Đang quét…") : OneLook.t("No Bluetooth devices", "Không thấy thiết bị nào")
        row: GlassRow {
            property string key: ""
            readonly property var dev: root.source.bluetoothDevices.find(d => d.address === key) ?? {}
            objectName: "bt:" + key
            width: 316
            kind: "choice"
            icon: dev.connected ? "bluetooth_connected" : "bluetooth"
            title: dev.name || key
            detail: root.source.bluetoothConnectingAddress === key
                ? OneLook.t("Connecting…", "Đang kết nối…")
                : (dev.battery !== undefined && dev.battery !== null && dev.battery !== "" ? dev.battery + "%" : (dev.connected ? OneLook.t("Connected", "Đã nối") : key))
            on: !!dev.connected
            onHeld: root.side.copy(key)
            onTapped: dev.connected ? root.source.disconnectBluetoothDevice(key) : root.source.connectBluetoothDevice(key)
        }
    }
}
