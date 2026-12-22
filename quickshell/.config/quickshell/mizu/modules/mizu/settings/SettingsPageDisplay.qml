import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 Display & brightness page: Light/Dark/Auto phone previews,
// per-monitor brightness sliders (internal backlight + DDC/CI external monitors),
// optional sync toggle, Night Light, and per-monitor shell scale.
SettingsPage {
    id: page

    readonly property var src: host ? host.source : null
    readonly property string themeMode: SettingsService.get("theme.mode")
    readonly property bool syncBrightness: SettingsService.flag("display.syncBrightness")
    readonly property var monitors: BrightnessService.monitors

    component ModeCard: Item {
        id: card
        property string modeId: "dark"
        property string label: "Dark"
        property bool isDarkPreview: true
        property bool isAuto: false
        readonly property bool selected: page.themeMode === card.modeId

        width: 156
        height: 186

        Rectangle {
            id: previewFrame
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96
            height: 126
            radius: 16
            color: card.isAuto ? SettingsLook.previewAutoBg : (card.isDarkPreview ? SettingsLook.previewDarkBg : SettingsLook.previewLightBg)
            border.width: card.selected ? 2.5 : 1
            border.color: card.selected ? SettingsLook.accent : SettingsLook.hairline(page.dark)
            clip: true
            antialiasing: true

            // Diagonal split for Auto mode preview
            Rectangle {
                visible: card.isAuto
                x: 48
                width: 48
                height: 126
                color: SettingsLook.previewLightBg
            }

            // Miniature time + card mock matching ColorOS 17 Display & brightness preview
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 22
                text: "10:30"
                color: card.isAuto ? SettingsLook.previewAutoInk : (card.isDarkPreview ? SettingsLook.previewDarkInk : SettingsLook.previewLightInk)
                font.family: SettingsLook.font
                font.pixelSize: 18
                font.weight: Font.Bold
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 62
                width: 68
                height: 12
                radius: 6
                color: card.isDarkPreview && !card.isAuto ? SettingsLook.previewDarkBar : SettingsLook.previewLightBar
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 80
                width: 52
                height: 10
                radius: 5
                color: card.isDarkPreview && !card.isAuto ? SettingsLook.previewDarkBar : SettingsLook.previewLightBar
                opacity: 0.7
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 102
                width: 34
                height: 10
                radius: 5
                color: SettingsLook.accent
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 136
            text: card.label
            color: card.selected ? SettingsLook.ink(page.dark) : SettingsLook.inkSub(page.dark)
            font.family: SettingsLook.font
            font.pixelSize: 13
            font.weight: card.selected ? Font.DemiBold : Font.Normal
        }

        // Radio ring
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 160
            width: 20
            height: 20
            radius: 10
            color: card.selected ? SettingsLook.accent : "transparent"
            border.width: card.selected ? 0 : 1.5
            border.color: SettingsLook.inkFaint(page.dark)
            antialiasing: true

            Rectangle {
                visible: card.selected
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                color: SettingsLook.white
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            pressAndHoldInterval: 450
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    SettingsLook.openContextFor(card, mouse.x, mouse.y, {
                        title: SettingsLook.t("Theme mode", "Chế độ màu"),
                        settingKey: "theme.mode",
                        copyValue: card.modeId
                    })
                } else {
                    SettingsService.set("theme.mode", card.modeId)
                }
            }
            onPressAndHold: mouse => {
                SettingsLook.openContextFor(card, mouse.x, mouse.y, {
                    title: SettingsLook.t("Theme mode", "Chế độ màu"),
                    settingKey: "theme.mode",
                    copyValue: card.modeId
                })
            }
        }
    }

    SectionCard {
        title: SettingsLook.t("Theme mode", "Chế độ màu")
        flowLayout: true

        Row {
            spacing: 18
            ModeCard {
                modeId: "light"
                label: SettingsLook.t("Light mode", "Chế độ sáng")
                isDarkPreview: false
            }
            ModeCard {
                modeId: "dark"
                label: SettingsLook.t("Dark mode", "Chế độ tối")
                isDarkPreview: true
            }
            ModeCard {
                modeId: "auto"
                label: SettingsLook.t("Auto", "Tự động")
                isAuto: true
            }
        }
    }

    SectionCard {
        title: SettingsLook.t("Brightness", "Độ sáng")
        subtitle: page.monitors.length > 0
            ? (page.monitors.length + (page.monitors.length === 1 ? " display" : " displays"))
            : (BrightnessService.detecting ? "detecting…" : "no controllable display")

        SettingToggle {
            visible: page.monitors.length > 1
            icon: "sync"
            label: SettingsLook.t("Sync all monitors", "Đồng bộ tất cả màn hình")
            detail: SettingsLook.t("Adjusting one slider moves every monitor proportionally", "Kéo một thanh sẽ chỉnh đều tất cả màn hình")
            checked: page.syncBrightness
            settingKey: "display.syncBrightness"
            onToggled: SettingsService.toggle("display.syncBrightness")
        }

        SettingSlider {
            visible: page.monitors.length > 1
            icon: "brightness_6"
            label: SettingsLook.t("All displays", "Tất cả màn hình")
            badgeText: SettingsLook.t("Global", "Chung")
            from: 1
            to: 100
            step: 1
            suffix: "%"
            value: Math.round(BrightnessService.brightness)
            copyValue: Math.round(BrightnessService.brightness) + "%"
            onMoved: v => BrightnessService.setGlobal(v)
            onResetAction: () => BrightnessService.setGlobal(75)
        }

        Repeater {
            model: page.monitors

            delegate: SettingSlider {
                id: monSlider
                required property var modelData
                icon: modelData.ddc ? "monitor" : "laptop"
                label: modelData.name
                badgeText: modelData.ddc ? ("DDC/CI · i2c-" + modelData.bus) : SettingsLook.t("Internal", "Tích hợp")
                from: 1
                to: 100
                step: 1
                suffix: "%"
                value: Math.round(modelData.percent)
                copyValue: modelData.name + " = " + Math.round(modelData.percent) + "%"
                customActions: [
                    { label: SettingsLook.t("Set to 50%", "Đặt 50%"), icon: "brightness_medium", action: () => BrightnessService.setMonitor(modelData.name, 50) },
                    { label: SettingsLook.t("Set to 100%", "Đặt 100%"), icon: "brightness_high", action: () => BrightnessService.setMonitor(modelData.name, 100) },
                    { label: SettingsLook.t("Re-detect displays", "Quét lại màn hình"), icon: "refresh", action: () => BrightnessService.redetect() }
                ]
                onResetAction: () => BrightnessService.setMonitor(modelData.name, 75)
                onMoved: v => {
                    if (page.syncBrightness && page.monitors.length > 1)
                        BrightnessService.setGlobal(v)
                    else
                        BrightnessService.setMonitor(modelData.name, v)
                }
            }
        }

        Item {
            visible: page.monitors.length === 0
            width: parent ? parent.width : 500
            height: 54

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: BrightnessService.detecting ? "progress_activity" : "brightness_low"
                    size: 20
                    color: SettingsLook.inkSub(page.dark)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: BrightnessService.detecting
                        ? SettingsLook.t("Scanning internal backlights and DDC/CI monitors…", "Đang quét đèn nền và màn hình DDC/CI…")
                        : SettingsLook.t("No brightness-controllable display detected yet.", "Chưa phát hiện màn hình hỗ trợ chỉnh độ sáng.")
                    color: SettingsLook.inkSub(page.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 13
                }
            }
        }

        SettingAction {
            icon: "refresh"
            label: SettingsLook.t("Re-detect displays", "Quét lại màn hình")
            detail: SettingsLook.t("Refresh eDP backlight and external DDC/CI buses", "Làm mới đèn nền eDP và bus DDC/CI")
            busy: BrightnessService.detecting
            onActivated: BrightnessService.redetect()
        }
    }

    SectionCard {
        title: SettingsLook.t("Comfort & scale", "Dịu mắt & tỉ lệ")

        SettingToggle {
            icon: "nightlight"
            badgeColor: SettingsLook.badge("display")
            label: "Night Light"
            detail: SettingsLook.t("Warm color temperature for evening use", "Ánh sáng ấm dịu mắt buổi tối")
            checked: page.src ? page.src.nightLightOn : false
            pinId: "nightlight"
            onToggled: if (page.src) page.src.toggleNightLight()
        }

        SettingStepper {
            icon: "aspect_ratio"
            label: SettingsLook.t("Shell size", "Tỉ lệ giao diện")
            detail: page.host && page.host.screenName !== "" ? page.host.screenName : SettingsLook.t("Current display", "Màn hình hiện tại")
            from: 0.5
            to: 3
            step: 0.05
            decimals: 2
            suffix: "×"
            value: page.host ? ShellScale.effectiveFor(page.host.screenName) : 1
            onMoved: v => { if (page.host) ShellScale.setScale(page.host.screenName, v) }
        }

        SettingAction {
            icon: "grid_view"
            badgeColor: SettingsLook.badge("niri")
            label: SettingsLook.t("Outputs & workspaces", "Màn hình & không gian làm việc")
            detail: SettingsLook.t("Open Niri output layout details", "Mở chi tiết cấu hình Niri")
            onActivated: if (page.host) page.host.goTo("niri")
        }
    }
}
