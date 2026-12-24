import QtQuick
import qs.services
import qs.modules.common.glass

// One slider for each display that can be dimmed, and one for all of them.
Column {
    id: root
    readonly property var names: BrightnessService.monitors.map(m => m.name)
    Component.onCompleted: BrightnessService.ensureDetected(() => {})

    component Line: Item {
        id: line
        property string title: ""
        property string icon: ""
        property real percent: 0
        signal moved(real to)
        width: root.width
        height: 60
        GlassIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: line.icon; size: 22 }
        GlassText { x: 48; width: parent.width - 390; anchors.verticalCenter: parent.verticalCenter; text: line.title; strong: true }
        GlassSlider {
            id: slider
            anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
            width: 300; implicitHeight: 42
            tone: Glass.amber
            value: line.percent
            caption: Math.round(shownValue) + "%"
            onMoved: to => line.moved(Math.max(1, Math.round(to)))
        }
    }

    Line {
        visible: root.names.length > 1
        icon: "brightness_6"
        title: Glass.t("All displays", "Tất cả màn hình")
        percent: BrightnessService.brightness
        onMoved: to => BrightnessService.setGlobal(to)
    }
    Repeater {
        // By name: a new reading must not build the slider again under the hand.
        model: root.names
        Line {
            required property string modelData
            readonly property var monitor: BrightnessService.monitors.find(m => m.name === modelData)
            icon: monitor && monitor.ddc ? "desktop_windows" : "laptop"
            title: modelData + (monitor && monitor.ddc ? "" : Glass.t(", built in", ", màn hình máy"))
            percent: monitor ? monitor.percent : 0
            onMoved: to => BrightnessService.setMonitor(modelData, to)
        }
    }
    GlassText {
        visible: root.names.length === 0
        x: 48; height: 60
        verticalAlignment: Text.AlignVCenter
        text: BrightnessService.detecting ? Glass.t("Looking for displays…", "Đang dò màn hình…") : Glass.t("No display that can be dimmed from here", "Không có màn hình nào chỉnh được độ sáng từ đây")
        soft: true
    }
}
