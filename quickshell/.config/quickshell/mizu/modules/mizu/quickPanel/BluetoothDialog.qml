import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.oneplus
import qs.modules.mizu.phone

// ColorOS 17 frosted glass Bluetooth device sheet for the phone Control Centre.
// Supports master toggle, connected-first sorting, battery pill bars, and
// right-click / long-press MAC address copy.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)

    property bool open: false
    property bool bluetoothOn: true
    property var devices: []           // [{address, name, connected, battery (-1 = unknown)}]
    property bool scanning: false
    property bool manualScanning: false
    property string connectingAddress: ""
    property string errorText: ""
    property string toastText: ""

    signal closeRequested()
    signal toggleRequested()
    signal scanRequested()
    signal advancedRequested()
    signal connectRequested(string address)
    signal disconnectRequested(string address)

    readonly property var sortedDevices: {
        const list = Array.isArray(root.devices) ? root.devices.slice() : []
        list.sort((a, b) => {
            if (!!a.connected !== !!b.connected)
                return a.connected ? -1 : 1
            return String(a.name || "").localeCompare(String(b.name || ""))
        })
        return list
    }

    function showToast(msg) {
        toastText = msg
        toastTimer.restart()
    }

    function copyAddress(addr) {
        Quickshell.execDetached(["wl-copy", String(addr)])
        showToast(OneLook.t("Copied address", "Đã sao chép địa chỉ MAC"))
    }

    Timer {
        id: toastTimer
        interval: 1800
        onTriggered: root.toastText = ""
    }

    anchors.fill: parent
    visible: opacity > 0
    opacity: root.open ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: root.open ? 160 : 200; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: mt.phoneScreenInset
        radius: mt.phoneCornerRadius - mt.phoneScreenInset
        color: Qt.rgba(0.02, 0.03, 0.06, 0.58)
        antialiasing: true

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: card
        x: 28
        y: root.open ? 170 : 194
        width: 598
        height: 970
        radius: 40
        scale: root.open ? 1 : 0.96
        transformOrigin: Item.Bottom
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.09, 0.11, 0.16, 0.94) }
            GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.08, 0.12, 0.96) }
        }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        clip: true
        antialiasing: true

        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 44; rightMargin: 44 }
            height: 1
            color: Qt.rgba(1, 1, 1, 0.28)
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            width: 56
            height: 5
            radius: 2.5
            color: Qt.rgba(1, 1, 1, 0.25)
        }

        Text {
            x: 28
            y: 34
            text: "Bluetooth"
            color: OneLook.ink
            font.family: OneLook.sans
            font.pixelSize: 28
            font.weight: Font.Bold
        }

        Row {
            anchors { right: parent.right; rightMargin: 24 }
            y: 30
            spacing: 10

            Rectangle {
                width: 40
                height: 40
                radius: 20
                color: advArea.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
                MaterialIcon { anchors.centerIn: parent; name: "tune"; size: 20; color: OneLook.ink }
                MouseArea {
                    id: advArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.advancedRequested()
                }
            }

            Rectangle {
                width: 40
                height: 40
                radius: 20
                color: scanArea.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
                opacity: root.manualScanning ? 0.5 : 1
                MaterialIcon {
                    anchors.centerIn: parent
                    name: "refresh"
                    size: 20
                    color: OneLook.ink
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 700
                        loops: Animation.Infinite
                        running: root.manualScanning
                    }
                }
                MouseArea {
                    id: scanArea
                    anchors.fill: parent
                    enabled: !root.manualScanning
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.scanRequested()
                }
            }

            // Master Bluetooth pill switch.
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 56
                height: 32
                radius: 16
                color: root.bluetoothOn ? OneLook.active : Qt.rgba(1, 1, 1, 0.18)
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    y: 3
                    x: root.bluetoothOn ? parent.width - width - 3 : 3
                    width: 26
                    height: 26
                    radius: 13
                    color: OneLook.ink
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleRequested()
                }
            }
        }

        Text {
            x: 28
            y: 84
            width: card.width - 56
            elide: Text.ElideRight
            text: OneLook.t("Paired devices · hold or right-click to copy MAC", "Thiết bị đã ghép nối · nhấn giữ / chuột phải để sao chép MAC")
            color: OneLook.inkFaint
            font.family: OneLook.sans
            font.pixelSize: 13
        }

        Rectangle {
            id: errorBanner
            visible: root.errorText !== ""
            x: 24
            y: 112
            width: card.width - 48
            height: visible ? errorLabel.implicitHeight + 18 : 0
            radius: 16
            color: Qt.rgba(OneLook.stop.r, OneLook.stop.g, OneLook.stop.b, 0.24)
            border.width: 1
            border.color: Qt.rgba(OneLook.stop.r, OneLook.stop.g, OneLook.stop.b, 0.50)

            Text {
                id: errorLabel
                anchors { fill: parent; margins: 10 }
                text: root.errorText
                color: OneLook.ink
                wrapMode: Text.Wrap
                font.family: OneLook.sans
                font.pixelSize: 13
            }
        }

        ListView {
            id: list
            x: 20
            y: errorBanner.visible ? errorBanner.y + errorBanner.height + 10 : 114
            width: card.width - 40
            height: card.height - y - 24
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.sortedDevices
            onContentYChanged: PanelActivity.touch()

            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool busy: root.connectingAddress === modelData.address
                readonly property int battery: (modelData.battery !== undefined && modelData.battery >= 0) ? Math.min(100, modelData.battery) : -1

                width: list.width
                height: 74
                radius: 22
                color: modelData.connected
                    ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.26)
                    : (rowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                border.width: 1
                border.color: modelData.connected
                    ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.65)
                    : Qt.rgba(1, 1, 1, 0.08)
                antialiasing: true

                Rectangle {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 44
                    radius: 22
                    color: row.modelData.connected ? OneLook.active : Qt.rgba(1, 1, 1, 0.12)

                    MaterialIcon {
                        anchors.centerIn: parent
                        size: 22
                        fill: 1
                        name: row.modelData.connected ? "bluetooth_connected" : "bluetooth"
                        color: OneLook.ink
                    }
                }

                Column {
                    x: 68
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 68 - (row.battery >= 0 ? 116 : 24)
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.name
                        color: OneLook.ink
                        font.family: OneLook.sans
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.busy ? OneLook.t("Working…", "Đang xử lý…")
                            : row.modelData.connected ? OneLook.t("Connected · tap to disconnect", "Đã kết nối · nhấn để ngắt")
                            : OneLook.t("Paired · tap to connect", "Đã ghép nối · nhấn để kết nối")
                        color: OneLook.inkSoft
                        font.family: OneLook.sans
                        font.pixelSize: 13
                    }
                }

                // Battery pill indicator.
                Rectangle {
                    visible: row.battery >= 0
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    width: 84
                    height: 30
                    radius: 15
                    color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 11
                            radius: 3
                            color: "transparent"
                            border.width: 1
                            border.color: OneLook.inkSoft

                            Rectangle {
                                x: 2
                                y: 2
                                width: Math.max(2, (parent.width - 4) * (row.battery / 100))
                                height: parent.height - 4
                                radius: 1.5
                                color: row.battery <= 20 ? OneLook.stop : OneLook.ink
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.battery + "%"
                            color: OneLook.ink
                            font.family: OneLook.sans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !row.busy
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            root.copyAddress(row.modelData.address)
                            return
                        }
                        if (row.modelData.connected)
                            root.disconnectRequested(row.modelData.address)
                        else
                            root.connectRequested(row.modelData.address)
                    }
                    onPressAndHold: root.copyAddress(row.modelData.address)
                }
            }

            SlimScrollBar {}
        }

        Column {
            visible: root.sortedDevices.length === 0 && !root.scanning
            anchors.centerIn: list
            spacing: 8
            MaterialIcon { anchors.horizontalCenter: parent.horizontalCenter; name: root.bluetoothOn ? "bluetooth_searching" : "bluetooth_disabled"; size: 36; color: OneLook.inkFaint }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: !root.bluetoothOn ? OneLook.t("Bluetooth is turned off", "Bluetooth đang tắt") : OneLook.t("No paired devices", "Chưa có thiết bị ghép nối")
                color: OneLook.inkSoft
                font.family: OneLook.sans
                font.pixelSize: 16
            }
        }

        Rectangle {
            visible: root.toastText !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 }
            width: toastLabel.implicitWidth + 32
            height: 36
            radius: 18
            color: Qt.rgba(0.12, 0.14, 0.20, 0.96)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)
            Text {
                id: toastLabel
                anchors.centerIn: parent
                text: root.toastText
                color: OneLook.ink
                font.family: OneLook.sans
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }
}
