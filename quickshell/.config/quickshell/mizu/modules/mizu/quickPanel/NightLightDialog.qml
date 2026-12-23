import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.oneplus

// ColorOS 17 frosted glass Night Light sheet for the phone Control Centre.
// Includes warm-to-cool Kelvin slider, 3 quick presets (3000K / 4000K / 4800K),
// and automatic schedule controls.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)

    property bool open: false
    property bool nightOn: false
    property int temperature: 4500
    property bool autoOn: false
    property int autoFrom: 20
    property int autoTo: 6

    readonly property int minKelvin: 2500
    readonly property int maxKelvin: 6000
    readonly property int intensityPercent:
        Math.round((root.maxKelvin - root.temperature) / (root.maxKelvin - root.minKelvin) * 100)

    readonly property var presets: [
        { kelvin: 3000, label: OneLook.t("Warm", "Ấm"), sub: "3000K" },
        { kelvin: 4000, label: OneLook.t("Reading", "Đọc sách"), sub: "4000K" },
        { kelvin: 4800, label: OneLook.t("Gentle", "Nhẹ"), sub: "4800K" }
    ]

    signal closeRequested()
    signal toggleRequested()
    signal temperatureMoved(int kelvin)
    signal autoRequested(bool on)
    signal scheduleRequested(int from, int to)

    function hourLabel(h) {
        const hh = ((h % 24) + 24) % 24
        return ((hh + 11) % 12 + 1) + ":00 " + (hh < 12 ? "AM" : "PM")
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
        y: root.open ? 280 : 304
        width: 598
        height: 540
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

        // Header.
        Text {
            x: 28
            y: 34
            text: OneLook.t("Night Light", "Chế độ ban đêm")
            color: OneLook.ink
            font.family: OneLook.sans
            font.pixelSize: 28
            font.weight: Font.Bold
        }

        Rectangle {
            anchors { right: parent.right; rightMargin: 28 }
            y: 34
            width: 56
            height: 32
            radius: 16
            color: root.nightOn ? OneLook.active : Qt.rgba(1, 1, 1, 0.18)
            Behavior on color { ColorAnimation { duration: 180 } }

            Rectangle {
                y: 3
                x: root.nightOn ? parent.width - width - 3 : 3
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

        // Intensity slider card.
        Rectangle {
            id: intensityCard
            x: 24
            y: 94
            width: card.width - 48
            height: 112
            radius: 26
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            Text {
                x: 20
                y: 16
                text: OneLook.t("Warmth intensity", "Độ ấm màu")
                color: OneLook.ink
                font.family: OneLook.sans
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Text {
                anchors { right: parent.right; rightMargin: 20 }
                y: 16
                text: root.temperature + "K · " + root.intensityPercent + "%"
                color: OneLook.inkSoft
                font.family: OneLook.sans
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            Rectangle {
                id: sliderTrack
                x: 20
                y: 56
                width: parent.width - 40
                height: 32
                radius: 16
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0.65, 0.78, 1.0, 0.42) }
                    GradientStop { position: 0.5; color: Qt.rgba(1.0, 0.80, 0.45, 0.72) }
                    GradientStop { position: 1.0; color: Qt.rgba(1.0, 0.52, 0.16, 0.90) }
                }
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16)

                readonly property real frac: Math.max(0, Math.min(1, (root.maxKelvin - root.temperature) / (root.maxKelvin - root.minKelvin)))

                Rectangle {
                    x: 4 + sliderTrack.frac * (sliderTrack.width - width - 8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    radius: 12
                    color: OneLook.ink
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.18)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    function setFromX(mx) {
                        const f = Math.max(0, Math.min(1, mx / sliderTrack.width))
                        const k = Math.round((root.maxKelvin - f * (root.maxKelvin - root.minKelvin)) / 100) * 100
                        root.temperatureMoved(Math.max(root.minKelvin, Math.min(root.maxKelvin, k)))
                    }
                    onPressed: mouse => setFromX(mouse.x)
                    onPositionChanged: mouse => { if (pressed) setFromX(mouse.x) }
                }
            }
        }

        // 3 one-tap Kelvin presets.
        Row {
            id: presetRow
            x: 24
            y: intensityCard.y + intensityCard.height + 16
            spacing: 10

            Repeater {
                model: root.presets

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: Math.abs(root.temperature - modelData.kelvin) <= 100
                    width: Math.floor((card.width - 48 - 20) / 3)
                    height: 70
                    radius: 22
                    color: selected ? OneLook.active : Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: selected ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(1, 1, 1, 0.12)
                    Behavior on color { ColorAnimation { duration: 160 } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            color: OneLook.ink
                            font.family: OneLook.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.sub
                            color: OneLook.inkSoft
                            font.family: OneLook.sans
                            font.pixelSize: 12
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.temperatureMoved(modelData.kelvin)
                    }
                }
            }
        }

        // Automatic schedule frosted card.
        Rectangle {
            id: schedCard
            x: 24
            y: presetRow.y + presetRow.height + 18
            width: card.width - 48
            height: 196
            radius: 26
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            Text {
                x: 20
                y: 18
                text: OneLook.t("Automatic schedule", "Lịch tự động")
                color: OneLook.ink
                font.family: OneLook.sans
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }

            Rectangle {
                anchors { right: parent.right; rightMargin: 20 }
                y: 14
                width: 56
                height: 32
                radius: 16
                color: root.autoOn ? OneLook.active : Qt.rgba(1, 1, 1, 0.18)
                Behavior on color { ColorAnimation { duration: 180 } }

                Rectangle {
                    y: 3
                    x: root.autoOn ? parent.width - width - 3 : 3
                    width: 26
                    height: 26
                    radius: 13
                    color: OneLook.ink
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.autoRequested(!root.autoOn)
                }
            }

            // From hour stepper.
            Row {
                x: 20
                y: 74
                width: parent.width - 40
                height: 48
                spacing: 12

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 110
                    text: OneLook.t("From", "Từ")
                    color: OneLook.inkSoft
                    font.family: OneLook.sans
                    font.pixelSize: 15
                }

                Item { width: Math.max(0, parent.width - 310); height: 1 }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Text { anchors.centerIn: parent; text: "−"; color: OneLook.ink; font.pixelSize: 20 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.scheduleRequested((root.autoFrom + 23) % 24, root.autoTo) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96
                    horizontalAlignment: Text.AlignHCenter
                    text: root.hourLabel(root.autoFrom)
                    color: OneLook.ink
                    font.family: OneLook.sans
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Text { anchors.centerIn: parent; text: "+"; color: OneLook.ink; font.pixelSize: 20 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.scheduleRequested((root.autoFrom + 1) % 24, root.autoTo) }
                }
            }

            // To hour stepper.
            Row {
                x: 20
                y: 132
                width: parent.width - 40
                height: 48
                spacing: 12

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 110
                    text: OneLook.t("To", "Đến")
                    color: OneLook.inkSoft
                    font.family: OneLook.sans
                    font.pixelSize: 15
                }

                Item { width: Math.max(0, parent.width - 310); height: 1 }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Text { anchors.centerIn: parent; text: "−"; color: OneLook.ink; font.pixelSize: 20 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.scheduleRequested(root.autoFrom, (root.autoTo + 23) % 24) }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96
                    horizontalAlignment: Text.AlignHCenter
                    text: root.hourLabel(root.autoTo)
                    color: OneLook.ink
                    font.family: OneLook.sans
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Text { anchors.centerIn: parent; text: "+"; color: OneLook.ink; font.pixelSize: 20 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.scheduleRequested(root.autoFrom, (root.autoTo + 1) % 24) }
                }
            }
        }
    }
}
