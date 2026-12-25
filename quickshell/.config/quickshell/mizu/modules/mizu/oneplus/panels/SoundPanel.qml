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

    // Keep outputs and per-app volumes balanced and responsive to available panel height.
    // Chrome (66+20=86), master slider (50), gap (8), apps label (34).
    readonly property real roomForLists: Math.max(170, (side && side.area ? side.area.height : 640) - 86 - 50 - 8 - 34)
    readonly property real appMinRows: 1.5
    readonly property real maxOutputRows: Math.max(2, Math.min(3, Math.floor((roomForLists - appMinRows * 66) / 52)))
    readonly property real outputRows: Math.min(maxOutputRows, Math.max(2, root.outs.length))
    readonly property real appRows: Math.max(1, Math.min(3, Math.floor((roomForLists - outputRows * 52) / 66)))

    GlassSlider {
        id: masterSlider
        icon: root.source.speakerOn ? "volume_up" : "volume_off"
        value: root.source.speakerVolume
        caption: root.source.speakerOn ? Math.round(masterSlider.shownValue) + "%" : OneLook.t("Muted", "Đang tắt")
        onMoved: percent => root.source.setSpeakerVolume(percent)
    }
    SideGap { }
    SideList {
        id: outputs
        rows: root.outputRows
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
    AppVolumes { source: root.source; kind: "sink-input"; rows: root.appRows }
}
