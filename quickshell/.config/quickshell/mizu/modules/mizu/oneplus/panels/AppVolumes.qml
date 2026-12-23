import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// The volume of each app that plays (kind "sink-input") or records ("source-output"): a key to mute it and a slider.
Column {
    id: root

    required property var source
    required property string kind
    property real rows: 2
    readonly property bool plays: kind === "sink-input"
    readonly property var streams: plays ? source.speakerStreams : source.microphoneStreams

    Component.onCompleted: { source.audioMixerActive = true; source.scanAudioDevices() }
    Component.onDestruction: source.audioMixerActive = false

    SideLabel { text: root.plays ? OneLook.t("Apps", "Từng ứng dụng") : OneLook.t("Apps that listen", "Ứng dụng đang nghe micro") }
    SideList {
        rows: root.rows
        pitch: 66
        keys: root.streams.map(s => s.id).join("\n")
        empty: root.plays ? OneLook.t("No app is playing", "Chưa ứng dụng nào phát tiếng") : OneLook.t("No app is listening", "Không ứng dụng nào nghe micro")
        row: Item {
            id: app
            property string key: ""
            readonly property var stream: root.streams.find(s => s.id === key) ?? { name: "", volume: 0, muted: false, corked: false }

            GlassText { x: 60; y: 0; width: 240; text: app.stream.name + (app.stream.corked ? OneLook.t(" · paused", " · tạm dừng") : ""); size: Glass.textSmall }
            OneKey {
                objectName: "mute:" + app.stream.name
                x: 4
                y: 20
                width: 40
                height: 40
                bare: true
                icon: root.plays ? (app.stream.muted ? "volume_off" : "volume_up") : (app.stream.muted ? "mic_off" : "mic")
                name: OneLook.t("Mute ", "Tắt tiếng ") + app.stream.name
                onTapped: root.source.setStreamMuted(root.kind, app.key, !app.stream.muted)
            }
            GlassSlider {
                objectName: "volume:" + app.stream.name
                x: 52
                y: 22
                width: 264
                height: 36
                opacity: app.stream.muted ? 0.5 : 1
                value: app.stream.volume
                onMoved: percent => root.source.setStreamVolume(root.kind, app.key, percent)
            }
        }
    }
}
