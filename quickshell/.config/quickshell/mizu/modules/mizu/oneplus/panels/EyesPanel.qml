import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Night Light warmth, schedule, presets and dark/light theme mode.
SidePage {
    id: root

    title: OneLook.t("Eyes", "Dịu mắt")
    keys: [{ icon: "dark_mode", name: OneLook.t("Night Light", "Đèn đêm"), on: () => root.source.nightLightOn, run: () => root.source.toggleNightLight() }]

    readonly property int span: Math.max(1, root.source.nightLightMaxKelvin - root.source.nightLightMinKelvin)
    readonly property real sliderPercent: ((root.source.nightLightMaxKelvin - root.source.nightLightTemperature) / span) * 100
    readonly property bool isDark: SettingsService.get("theme.mode") !== "light"

    GlassRow {
        objectName: "eyes:toggle"
        width: 316
        kind: "switch"
        icon: "light_mode"
        title: OneLook.t("Night Light", "Đèn đêm")
        detail: root.source.nightLightOn ? root.source.nightLightTemperature + " K" : OneLook.t("Off", "Tắt")
        on: root.source.nightLightOn
        onTapped: root.source.toggleNightLight()
    }
    SideGap { }
    GlassSlider {
        icon: "thermostat"
        tone: Glass.amber
        value: root.sliderPercent
        caption: root.source.nightLightTemperature + " K"
        onMoved: percent => root.source.setNightLightTemperature(Math.round(root.source.nightLightMaxKelvin - (percent / 100) * root.span))
    }
    SideGap { }
    Row {
        width: 316
        spacing: 8
        Repeater {
            model: [3000, 4000, 4800]
            GlassRow {
                required property int modelData
                width: 100
                kind: "choice"
                implicitHeight: 40
                title: modelData + " K"
                on: Math.abs(root.source.nightLightTemperature - modelData) < 150
                onTapped: root.source.setNightLightTemperature(modelData)
            }
        }
    }
    SideGap { }
    GlassRow {
        objectName: "eyes:auto"
        width: 316
        kind: "switch"
        icon: "schedule"
        title: OneLook.t("Schedule", "Lịch tự động")
        detail: root.source.nightLightAutoFrom + ":00 – " + root.source.nightLightAutoTo + ":00"
        on: root.source.nightLightAuto
        onTapped: root.source.setNightLightAuto(!root.source.nightLightAuto)
    }
    Row {
        visible: root.source.nightLightAuto
        width: 316
        spacing: 8
        GlassRow {
            width: 154
            kind: "action"
            icon: "bedtime"
            title: OneLook.t("Start ", "Từ ") + root.source.nightLightAutoFrom + ":00"
            onTapped: root.source.setNightLightSchedule((root.source.nightLightAutoFrom + 1) % 24, root.source.nightLightAutoTo)
        }
        GlassRow {
            width: 154
            kind: "action"
            icon: "wb_sunny"
            title: OneLook.t("End ", "Đến ") + root.source.nightLightAutoTo + ":00"
            onTapped: root.source.setNightLightSchedule(root.source.nightLightAutoFrom, (root.source.nightLightAutoTo + 1) % 24)
        }
    }
    GlassRow {
        objectName: "eyes:theme"
        width: 316
        kind: "switch"
        icon: "contrast"
        title: OneLook.t("Dark mode", "Chế độ tối")
        detail: root.isDark ? OneLook.t("Dark", "Tối") : OneLook.t("Light", "Sáng")
        on: root.isDark
        onTapped: SettingsService.set("theme.mode", root.isDark ? "light" : "dark")
    }
}
