import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Microphone level, input device choice, and per-app recording streams.
SidePage {
    id: root

    title: OneLook.t("Microphone", "Micro")
    keys: [{ icon: "mic_off", name: OneLook.t("Mute", "Tắt micro"), on: () => !root.source.microphoneOn, run: () => root.source.toggleMicrophone() }]

    GlassSlider {
        icon: root.source.microphoneOn ? "mic" : "mic_off"
        tone: root.source.microphoneOn ? Glass.blue : Glass.red
        value: root.source.microphoneVolume
        caption: root.source.microphoneOn ? Math.round(root.source.microphoneVolume) + "%" : OneLook.t("Muted", "Đang tắt")
        onMoved: percent => root.source.setMicrophoneVolume(percent)
    }
    SideGap { }
    SideLabel { text: OneLook.t("Input devices", "Thiết bị thu") }
    SideList {
        rows: 3
        keys: root.source.microphoneDevices.map(d => d.id).join("\n")
        empty: OneLook.t("No microphone found", "Không thấy micro nào")
        row: GlassRow {
            property string key: ""
            readonly property var dev: root.source.microphoneDevices.find(d => d.id === key) ?? {}
            objectName: "mic:" + key
            width: 316
            kind: "choice"
            icon: "mic"
            title: dev.name ?? ""
            detail: dev.active ? OneLook.t("Active", "Đang dùng") : ""
            on: !!dev.active
            onTapped: root.source.setDefaultSource(key)
        }
    }
    AppVolumes { source: root.source; kind: "source-output" }
}
