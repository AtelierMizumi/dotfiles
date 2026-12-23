import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.oneplus
import qs.modules.mizu.phone

// ColorOS 17 frosted glass Volume Mixer & Audio Device sheet for the phone Control Centre.
// Includes a master volume/mute card, expandable device picker, and per-app sliders.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)

    property bool open: false
    property string kind: "speaker"        // "speaker" or "microphone"
    property string title: "Speaker"
    property string deviceCaption: "Output"
    property real masterVolume: 100
    property bool masterMuted: false
    property var devices: []               // [{id, name, active}]
    property var streams: []               // [{id, name, volume, muted, corked}]
    property bool scanning: false
    property bool manualScanning: false
    property string selectingDeviceId: ""
    property string errorText: ""

    signal closeRequested()
    signal scanRequested()
    signal masterVolumeMoved(real value)
    signal masterMuteToggled()
    signal deviceSelected(string id)
    signal streamVolumeChanged(string id, real value)
    signal streamMuteToggled(string id, bool muted)
    signal streamDragStarted(string id)
    signal streamDragEnded(string id)

    anchors.fill: parent
    visible: opacity > 0
    opacity: root.open ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: root.open ? 160 : 200; easing.type: Easing.OutCubic }
    }

    readonly property var activeDevice: {
        for (const d of devices) {
            if (d.active)
                return d
        }
        return null
    }
    readonly property var otherDevices: devices.filter(d => !d.active)

    property bool deviceListExpanded: false
    property bool masterDragging: false
    property real masterDragValue: 0
    readonly property real shownMasterVolume: masterDragging ? masterDragValue : Math.max(0, Math.min(100, root.masterVolume))

    onOpenChanged: if (!open) deviceListExpanded = false
    onDevicesChanged: if (otherDevices.length === 0) deviceListExpanded = false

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
            text: root.title
            color: OneLook.ink
            font.family: OneLook.sans
            font.pixelSize: 28
            font.weight: Font.Bold
        }

        // Refresh button.
        Rectangle {
            anchors { right: parent.right; rightMargin: 24 }
            y: 30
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

        // Master volume frosted card.
        Rectangle {
            id: masterCard
            x: 24
            y: 88
            width: card.width - 48
            height: 82
            radius: 24
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            Text {
                x: 18
                y: 12
                text: OneLook.t("Master", "Âm lượng chính")
                color: OneLook.inkSoft
                font.family: OneLook.sans
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Text {
                anchors { right: parent.right; rightMargin: 18 }
                y: 12
                text: root.masterMuted ? OneLook.t("Muted", "Tắt tiếng") : Math.round(root.shownMasterVolume) + "%"
                color: root.masterMuted ? OneLook.inkFaint : OneLook.ink
                font.family: OneLook.sans
                font.pixelSize: 12
                font.weight: Font.Bold
            }

            Rectangle {
                id: masterMuteBtn
                x: 14
                y: 36
                width: 36
                height: 36
                radius: 18
                color: root.masterMuted ? Qt.rgba(OneLook.stop.r, OneLook.stop.g, OneLook.stop.b, 0.35) : Qt.rgba(1, 1, 1, 0.14)
                MaterialIcon {
                    anchors.centerIn: parent
                    size: 19
                    fill: 1
                    color: OneLook.ink
                    name: root.masterMuted
                        ? (root.kind === "microphone" ? "mic_off" : "volume_off")
                        : (root.kind === "microphone" ? "mic" : "volume_up")
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.masterMuteToggled()
                }
            }

            Rectangle {
                id: masterTrack
                x: 62
                y: 39
                width: parent.width - 78
                height: 30
                radius: 15
                color: Qt.rgba(1, 1, 1, 0.12)
                clip: true

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.shownMasterVolume / 100))
                    height: parent.height
                    radius: 15
                    color: root.masterMuted ? Qt.rgba(1, 1, 1, 0.25) : OneLook.active
                    Behavior on width {
                        enabled: !root.masterDragging
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    function updateMaster(mx) {
                        const pct = Math.max(0, Math.min(100, (mx / masterTrack.width) * 100))
                        root.masterDragValue = pct
                        root.masterVolumeMoved(pct)
                        PanelActivity.touch()
                    }
                    onPressed: mouse => {
                        root.masterDragging = true
                        updateMaster(mouse.x)
                    }
                    onPositionChanged: mouse => { if (pressed) updateMaster(mouse.x) }
                    onReleased: root.masterDragging = false
                    onCanceled: root.masterDragging = false
                }
            }
        }

        // Expandable Output / Input device picker card.
        Rectangle {
            id: deviceCard
            x: 24
            y: masterCard.y + masterCard.height + 12
            width: card.width - 48
            height: 60 + (root.deviceListExpanded ? Math.min(200, root.otherDevices.length * 50) + 8 : 0)
            radius: 24
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
            clip: true
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Item {
                width: parent.width
                height: 60

                MaterialIcon {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.kind === "microphone" ? "settings_voice" : "speaker"
                    size: 20
                    color: OneLook.active
                }

                Column {
                    x: 48
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 96
                    Text {
                        text: root.deviceCaption
                        color: OneLook.inkFaint
                        font.family: OneLook.sans
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.activeDevice ? root.activeDevice.name : OneLook.t("No device", "Không có thiết bị")
                        color: OneLook.ink
                        font.family: OneLook.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                }

                MaterialIcon {
                    visible: root.otherDevices.length > 0
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    name: root.deviceListExpanded ? "expand_less" : "expand_more"
                    size: 22
                    color: OneLook.inkSoft
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.otherDevices.length > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.deviceListExpanded = !root.deviceListExpanded
                }
            }

            Column {
                visible: root.deviceListExpanded
                x: 10
                y: 60
                width: parent.width - 20
                spacing: 4

                Repeater {
                    model: root.otherDevices

                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 46
                        radius: 16
                        color: devArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        opacity: root.selectingDeviceId === modelData.id ? 0.55 : 1

                        Text {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 28
                            elide: Text.ElideRight
                            text: modelData.name
                            color: OneLook.inkSoft
                            font.family: OneLook.sans
                            font.pixelSize: 14
                        }

                        MouseArea {
                            id: devArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.deviceSelected(modelData.id)
                                root.deviceListExpanded = false
                            }
                        }
                    }
                }
            }
        }

        Text {
            id: mixerLabel
            x: 28
            y: deviceCard.y + deviceCard.height + 18
            text: root.kind === "microphone" ? OneLook.t("Recording apps", "Ứng dụng đang ghi âm") : OneLook.t("App volumes", "Âm lượng từng ứng dụng")
            color: OneLook.inkFaint
            font.family: OneLook.sans
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        ListView {
            id: mixerList
            x: 24
            y: mixerLabel.y + 28
            width: card.width - 48
            height: card.height - y - 24
            clip: true
            spacing: 10
            boundsBehavior: Flickable.StopAtBounds
            model: root.streams
            onContentYChanged: PanelActivity.touch()

            delegate: Rectangle {
                id: streamRow
                required property var modelData

                property bool dragging: false
                property real dragValue: 0
                readonly property real shownValue: dragging ? dragValue : streamRow.modelData.volume

                width: mixerList.width
                height: 82
                radius: 22
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                Text {
                    x: 16
                    y: 12
                    width: parent.width - 84
                    elide: Text.ElideRight
                    text: streamRow.modelData.name + (streamRow.modelData.corked ? "  ·  paused" : "")
                    color: OneLook.ink
                    font.family: OneLook.sans
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors { right: parent.right; rightMargin: 16 }
                    y: 13
                    text: Math.round(streamRow.shownValue) + "%"
                    color: OneLook.inkSoft
                    font.family: OneLook.sans
                    font.pixelSize: 12
                }

                Rectangle {
                    id: track
                    x: 16
                    y: 42
                    width: parent.width - 78
                    height: 24
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.12)
                    clip: true

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, streamRow.shownValue / 100))
                        height: parent.height
                        radius: 12
                        color: streamRow.modelData.muted ? Qt.rgba(1, 1, 1, 0.25) : OneLook.active
                        Behavior on width {
                            enabled: !streamRow.dragging
                            NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true

                        function setFromX(mx) {
                            const p = Math.max(0, Math.min(1, mx / track.width))
                            streamRow.dragValue = p * 100
                            root.streamVolumeChanged(streamRow.modelData.id, streamRow.dragValue)
                            PanelActivity.touch()
                        }

                        onPressed: mouse => {
                            streamRow.dragging = true
                            root.streamDragStarted(streamRow.modelData.id)
                            setFromX(mouse.x)
                        }
                        onPositionChanged: mouse => { if (pressed) setFromX(mouse.x) }
                        onReleased: {
                            streamRow.dragging = false
                            root.streamDragEnded(streamRow.modelData.id)
                        }
                        onCanceled: {
                            streamRow.dragging = false
                            root.streamDragEnded(streamRow.modelData.id)
                        }
                    }
                }

                Rectangle {
                    id: muteButton
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: track.verticalCenter }
                    width: 38
                    height: 38
                    radius: 19
                    color: streamRow.modelData.muted
                        ? Qt.rgba(OneLook.stop.r, OneLook.stop.g, OneLook.stop.b, 0.35)
                        : (muteArea.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10))

                    MaterialIcon {
                        anchors.centerIn: parent
                        size: 19
                        fill: 1
                        color: OneLook.ink
                        name: streamRow.modelData.muted
                            ? (root.kind === "microphone" ? "mic_off" : "volume_off")
                            : (root.kind === "microphone" ? "mic" : "volume_up")
                    }

                    MouseArea {
                        id: muteArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.streamMuteToggled(streamRow.modelData.id, !streamRow.modelData.muted)
                    }
                }
            }

            SlimScrollBar {}
        }

        Column {
            visible: root.streams.length === 0 && !root.scanning
            anchors.centerIn: mixerList
            spacing: 8
            MaterialIcon { anchors.horizontalCenter: parent.horizontalCenter; name: root.kind === "microphone" ? "mic_none" : "graphic_eq"; size: 36; color: OneLook.inkFaint }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.kind === "microphone" ? OneLook.t("Nothing's recording right now", "Không có ứng dụng ghi âm") : OneLook.t("Nothing's playing right now", "Không có âm thanh đang phát")
                color: OneLook.inkSoft
                font.family: OneLook.sans
                font.pixelSize: 16
            }
        }
    }
}
