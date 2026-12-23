import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// The volume, every output with its EQ presets, and each app.
SidePage {
    id: root

    title: OneLook.t("Headphones", "Tai nghe")
    keys: [{ icon: "volume_off", name: OneLook.t("Mute", "Tắt tiếng"), on: () => !root.source.speakerOn, run: () => root.source.toggleSpeaker() }]
    Component.onCompleted: { EqService.near = true; outputs.reveal(EqService.current) }
    Component.onDestruction: EqService.near = false

    readonly property var glyphs: ({ speaker: "volume_up", hdmi: "tv", bluetooth: "headphones", usb: "speaker", headphones: "graphic_eq" })
    readonly property var outs: EqService.devices.reduce((all, d) => all.concat(d.presets.map(p => ({ id: p.id, kind: d.kind,
        icon: p.label === "No EQ" ? "headphones" : root.glyphs[d.kind],
        title: d.kind === "speaker" ? OneLook.t("Speakers", "Loa máy") : d.device,
        detail: p.label !== "" ? OneLook.preset(p.label) : ({ speaker: "Laptop", hdmi: OneLook.t("Monitor", "Màn hình"), bluetooth: "Bluetooth", usb: OneLook.t("Without EQ", "Thẳng vào DAC") })[d.kind] }))), [])

    GlassSlider {
        icon: root.source.speakerOn ? "volume_up" : "volume_off"
        value: root.source.speakerVolume
        caption: root.source.speakerOn ? Math.round(root.source.speakerVolume) + "%" : OneLook.t("Muted", "Đang tắt")
        onMoved: percent => root.source.setSpeakerVolume(percent)
    }
    SideGap { }
    SideList {
        id: outputs
        Component.onCompleted: rows = Math.max(2, Math.min(6, root.outs.length))
        keys: root.outs.map(o => o.id).join("\n")
        empty: OneLook.t("No output found", "Không thấy đầu ra nào")
        row: GlassRow {
            property string key: ""
            readonly property var out: root.outs.find(o => o.id === key) ?? {}
            objectName: "row:" + key
            width: 316
            kind: "choice"
            icon: out.icon ?? ""
            title: out.title ?? ""
            detail: EqService.error !== "" && on ? EqService.error : out.detail ?? ""
            on: EqService.current === key
            onTapped: { EqService.use(key); root.source.refreshSoon() }
        }
    }
    AppVolumes { source: root.source; kind: "sink-input" }
}
