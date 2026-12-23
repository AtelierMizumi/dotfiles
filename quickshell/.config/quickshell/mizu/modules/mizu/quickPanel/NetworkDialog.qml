import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.oneplus
import qs.modules.mizu.phone

// ColorOS 17 frosted glass Wi-Fi picker sheet for the phone Control Centre.
// Supports master Wi-Fi toggle, live search filter, connected network priority,
// inline password reveal/hide, and right-click / long-press SSID copy.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)

    property bool open: false
    property bool networkOn: true
    property var networks: []          // [{ssid, signal, secured, connected}]
    property bool scanning: false
    property bool manualScanning: false
    property string connectingSsid: ""
    property string errorText: ""
    property string searchQuery: ""
    property bool showPassword: false
    property string expandedSsid: ""
    property string toastText: ""

    signal closeRequested()
    signal toggleRequested()
    signal scanRequested()
    signal advancedRequested()
    signal connectRequested(string ssid, string password)
    signal disconnectRequested(string ssid)

    readonly property var filteredNetworks: {
        const q = root.searchQuery.trim().toLowerCase()
        const src = Array.isArray(root.networks) ? root.networks : []
        const list = q === "" ? src.slice() : src.filter(n => String(n.ssid || "").toLowerCase().indexOf(q) >= 0)
        list.sort((a, b) => {
            if (!!a.connected !== !!b.connected)
                return a.connected ? -1 : 1
            return (b.signal || 0) - (a.signal || 0)
        })
        return list
    }

    function showToast(msg) {
        toastText = msg
        toastTimer.restart()
    }

    function copyText(value, label) {
        Quickshell.execDetached(["wl-copy", String(value)])
        showToast(label)
    }

    function signalIcon(sig) {
        if (sig >= 75)
            return "signal_wifi_4_bar"
        if (sig >= 50)
            return "network_wifi_3_bar"
        if (sig >= 25)
            return "network_wifi_2_bar"
        return "network_wifi_1_bar"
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

    onOpenChanged: {
        if (!open) {
            expandedSsid = ""
            showPassword = false
            searchQuery = ""
        }
    }
    onNetworksChanged: {
        if (expandedSsid !== "" && !networks.some(n => n.ssid === expandedSsid))
            expandedSsid = ""
    }

    // Dimming backdrop.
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

    // Frosted glass ColorOS 17 sheet.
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

        // Specular top hairline.
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 44; rightMargin: 44 }
            height: 1
            color: Qt.rgba(1, 1, 1, 0.28)
        }

        // Handle pill.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            width: 56
            height: 5
            radius: 2.5
            color: Qt.rgba(1, 1, 1, 0.25)
        }

        // Header.
        Text {
            x: 28
            y: 34
            text: "Wi-Fi"
            color: OneLook.ink
            font.family: OneLook.sans
            font.pixelSize: 28
            font.weight: Font.Bold
        }

        Row {
            anchors { right: parent.right; rightMargin: 24 }
            y: 30
            spacing: 10

            // Advanced button.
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

            // Scan / refresh button.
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

            // Master Wi-Fi pill switch.
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 56
                height: 32
                radius: 16
                color: root.networkOn ? OneLook.active : Qt.rgba(1, 1, 1, 0.18)
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    y: 3
                    x: root.networkOn ? parent.width - width - 3 : 3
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

        // Search filter pill.
        Rectangle {
            id: searchBar
            x: 24
            y: 86
            width: card.width - 48
            height: 44
            radius: 22
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: searchInput.activeFocus ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.7) : Qt.rgba(1, 1, 1, 0.10)

            MaterialIcon {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 19
                color: OneLook.inkFaint
            }

            TextInput {
                id: searchInput
                anchors {
                    left: parent.left; leftMargin: 42
                    right: parent.right; rightMargin: 40
                    verticalCenter: parent.verticalCenter
                }
                text: root.searchQuery
                onTextChanged: root.searchQuery = text
                color: OneLook.ink
                font.family: OneLook.sans
                font.pixelSize: 15
                clip: true

                Text {
                    visible: searchInput.text === "" && !searchInput.activeFocus
                    anchors.verticalCenter: parent.verticalCenter
                    text: OneLook.t("Search networks…", "Tìm mạng Wi-Fi…")
                    color: OneLook.inkFaint
                    font.family: OneLook.sans
                    font.pixelSize: 15
                }
            }

            MouseArea {
                visible: root.searchQuery !== ""
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                width: 28; height: 28
                cursorShape: Qt.PointingHandCursor
                onClicked: searchInput.text = ""
                MaterialIcon { anchors.centerIn: parent; name: "close"; size: 17; color: OneLook.inkSoft }
            }
        }

        // Error banner.
        Rectangle {
            id: errorBanner
            visible: root.errorText !== ""
            x: 24
            y: 142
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

        // Network list.
        ListView {
            id: list
            x: 20
            y: errorBanner.visible ? errorBanner.y + errorBanner.height + 10 : 144
            width: card.width - 40
            height: card.height - y - 24
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.filteredNetworks
            onContentYChanged: PanelActivity.touch()

            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool busy: root.connectingSsid === modelData.ssid
                readonly property bool expanded: root.expandedSsid === modelData.ssid && !modelData.connected && modelData.secured

                width: list.width
                height: expanded ? 132 : 68
                radius: 22
                color: modelData.connected
                    ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.26)
                    : (mainArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                border.width: 1
                border.color: modelData.connected
                    ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.65)
                    : Qt.rgba(1, 1, 1, 0.08)
                antialiasing: true
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Rectangle {
                    x: 12
                    y: 13
                    width: 42
                    height: 42
                    radius: 21
                    color: row.modelData.connected ? OneLook.active : Qt.rgba(1, 1, 1, 0.12)

                    MaterialIcon {
                        anchors.centerIn: parent
                        size: 21
                        fill: 1
                        name: root.signalIcon(row.modelData.signal || 0)
                        color: OneLook.ink
                    }
                }

                Text {
                    x: 66
                    y: 13
                    width: parent.width - 66 - (row.modelData.connected ? 124 : 90)
                    elide: Text.ElideRight
                    text: row.modelData.ssid
                    color: OneLook.ink
                    font.family: OneLook.sans
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }

                Text {
                    x: 66
                    y: 37
                    text: row.busy ? OneLook.t("Connecting…", "Đang kết nối…")
                        : row.modelData.connected ? OneLook.t("Connected", "Đã kết nối")
                        : (row.modelData.secured ? OneLook.t("Secured", "Bảo mật") : OneLook.t("Open", "Mở"))
                          + (row.modelData.signal !== undefined ? " · " + row.modelData.signal + "%" : "")
                    color: OneLook.inkSoft
                    font.family: OneLook.sans
                    font.pixelSize: 13
                }

                // Right-side status: Disconnect pill or lock icon.
                Rectangle {
                    visible: row.modelData.connected
                    anchors { right: parent.right; rightMargin: 12 }
                    y: 18
                    width: discText.implicitWidth + 22
                    height: 32
                    radius: 16
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Text {
                        id: discText
                        anchors.centerIn: parent
                        text: OneLook.t("Disconnect", "Ngắt")
                        color: OneLook.ink
                        font.family: OneLook.sans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.disconnectRequested(row.modelData.ssid)
                    }
                }

                MaterialIcon {
                    visible: row.modelData.secured && !row.modelData.connected
                    anchors { right: parent.right; rightMargin: 16 }
                    y: 24
                    size: 19
                    color: OneLook.inkFaint
                    name: "lock"
                }

                MouseArea {
                    id: mainArea
                    width: parent.width
                    height: 68
                    hoverEnabled: true
                    enabled: !row.busy
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            root.copyText(row.modelData.ssid, OneLook.t("Copied SSID", "Đã sao chép tên mạng"))
                            return
                        }
                        if (row.modelData.connected) {
                            root.disconnectRequested(row.modelData.ssid)
                        } else if (row.modelData.secured) {
                            root.expandedSsid = row.expanded ? "" : row.modelData.ssid
                        } else {
                            root.connectRequested(row.modelData.ssid, "")
                        }
                    }
                    onPressAndHold: root.copyText(row.modelData.ssid, OneLook.t("Copied SSID", "Đã sao chép tên mạng"))
                }

                // Inline password field with show/hide eye toggle.
                Item {
                    visible: row.expanded
                    x: 14
                    y: 74
                    width: parent.width - 28
                    height: 46

                    Rectangle {
                        id: passField
                        width: parent.width - 104
                        height: 44
                        radius: 22
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        border.color: passInput.activeFocus ? Qt.rgba(OneLook.active.r, OneLook.active.g, OneLook.active.b, 0.8) : Qt.rgba(1, 1, 1, 0.12)

                        TextInput {
                            id: passInput
                            anchors {
                                fill: parent
                                leftMargin: 18
                                rightMargin: 42
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            color: OneLook.ink
                            font.family: OneLook.sans
                            font.pixelSize: 15
                            clip: true
                            focus: row.expanded
                            Keys.onReturnPressed: connectButton.go()
                            Keys.onEscapePressed: root.expandedSsid = ""

                            Text {
                                visible: passInput.text === "" && !passInput.activeFocus
                                anchors.verticalCenter: parent.verticalCenter
                                text: OneLook.t("Password", "Mật khẩu")
                                color: OneLook.inkFaint
                                font.family: OneLook.sans
                                font.pixelSize: 15
                            }
                        }

                        MouseArea {
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            width: 30; height: 30
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showPassword = !root.showPassword
                            MaterialIcon {
                                anchors.centerIn: parent
                                name: root.showPassword ? "visibility_off" : "visibility"
                                size: 18
                                color: OneLook.inkSoft
                            }
                        }
                    }

                    Rectangle {
                        id: connectButton
                        anchors { left: passField.right; leftMargin: 8 }
                        width: 96
                        height: 44
                        radius: 22
                        color: connectArea.containsMouse ? Qt.lighter(OneLook.active, 1.12) : OneLook.active

                        function go() {
                            root.connectRequested(row.modelData.ssid, passInput.text)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: OneLook.t("Connect", "Kết nối")
                            color: OneLook.ink
                            font.family: OneLook.sans
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: connectArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: connectButton.go()
                        }
                    }
                }
            }

            SlimScrollBar {}
        }

        // Empty state.
        Column {
            visible: root.filteredNetworks.length === 0 && !root.scanning
            anchors.centerIn: list
            spacing: 8
            MaterialIcon { anchors.horizontalCenter: parent.horizontalCenter; name: root.networkOn ? "wifi_find" : "wifi_off"; size: 36; color: OneLook.inkFaint }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: !root.networkOn ? OneLook.t("Wi-Fi is turned off", "Wi-Fi đang tắt") : OneLook.t("No networks found", "Không tìm thấy mạng")
                color: OneLook.inkSoft
                font.family: OneLook.sans
                font.pixelSize: 16
            }
        }

        // Copy feedback toast.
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
