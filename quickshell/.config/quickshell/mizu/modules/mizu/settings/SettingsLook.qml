pragma Singleton
import QtQuick
import qs.services
import qs.modules.common

// ColorOS 17 Settings visual tokens: calm OLED dark / crisp light grouped cards,
// subtle hairlines, rounded pill switches & thick pill sliders. Zero hard shadows or leaning plates.
QtObject {
    readonly property color accent: Qt.tint("#1b6fe6", Qt.alpha(Qt.hsva(Tokens.accent.hsvHue, Math.min(Tokens.accent.hsvSaturation, 0.62), 0.92, 1), 0.20))
    readonly property color accentLight: "#38bdf8"
    readonly property color accentPressed: Qt.darker(accent, 1.12)
    readonly property color white: "#ffffff"
    readonly property color danger: "#e5484d"
    readonly property color popoverDark: "#24252a"
    readonly property color toastDark: "#2c2d33"
    readonly property color toastLight: "#1c1c1e"
    readonly property color previewDarkBg: "#0f1116"
    readonly property color previewLightBg: "#f4f6fa"
    readonly property color previewAutoBg: "#1c2029"
    readonly property color previewAutoInk: "#7c889c"
    readonly property color previewDarkInk: "#e5e9f0"
    readonly property color previewLightInk: "#1f2430"
    readonly property color previewDarkBar: "#252932"
    readonly property color previewLightBar: "#dfe4ec"
    readonly property color switchOffDark: Qt.rgba(1, 1, 1, 0.20)
    readonly property color switchOffLight: Qt.rgba(0, 0, 0, 0.16)

    // Solid circular badge colors for ColorOS 17 Settings categories.
    readonly property var badges: ({
        quick: "#2979ff",
        display: "#f59e0b",
        appearance: "#8b5cf6",
        bar: "#06b6d4",
        desktop: "#10b981",
        general: "#6366f1",
        niri: "#14b8a6",
        about: "#64748b"
    })
    function badge(id) { return badges[id] || accent }
    readonly property string font: Theme.fontFamily
    readonly property bool vi: SettingsService.get("system.language") !== "en"

    function t(english, vietnamese) { return vi ? vietnamese : english }

    function canvas(dark) { return dark ? "#090a0d" : "#f4f5f7" }
    function rail(dark) { return dark ? "#0f1116" : "#eceef2" }
    function card(dark) { return dark ? "#1c1c1e" : "#ffffff" }
    function cardHover(dark) { return dark ? "#262629" : "#eef0f4" }
    function cardActive(dark) { return dark ? Qt.rgba(0.11, 0.44, 0.90, 0.22) : Qt.rgba(0.11, 0.44, 0.90, 0.11) }
    function pill(dark) { return dark ? "#2a2b30" : "#e9ecf1" }
    function pillHover(dark) { return dark ? "#34363c" : "#dfe3ea" }
    function hairline(dark) { return dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07) }
    function divider(dark) { return dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06) }
    function ink(dark) { return dark ? "#ffffff" : "#111318" }
    function inkSub(dark) { return dark ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0.07, 0.07, 0.09, 0.58) }
    function inkFaint(dark) { return dark ? Qt.rgba(1, 1, 1, 0.40) : Qt.rgba(0.07, 0.07, 0.09, 0.38) }
    function switchOff(dark) { return dark ? switchOffDark : switchOffLight }
    function track(dark) { return dark ? "#2b2c31" : "#e4e7ed" }

    // Finds the nearest SettingsFace host that exposes `openContextMenu`.
    function openContextFor(item, localX, localY, spec) {
        for (let p = item ? item.parent : null; p; p = p.parent) {
            if (typeof p.openContextMenu === "function") {
                const pt = item.mapToItem(p, localX, localY)
                p.openContextMenu(spec, pt.x, pt.y)
                return true
            }
        }
        return false
    }

    // Checks whether a pinId is currently pinned to Control Centre.
    function isPinned(pinId) {
        if (!pinId)
            return false
        const list = SettingsService.get("control.pinned")
        return Array.isArray(list) && list.indexOf(pinId) >= 0
    }

    function togglePin(pinId) {
        if (!pinId)
            return false
        const cur = SettingsService.get("control.pinned")
        const list = Array.isArray(cur) ? cur.slice() : []
        const idx = list.indexOf(pinId)
        if (idx >= 0) {
            list.splice(idx, 1)
            SettingsService.set("control.pinned", list)
            return false
        }
        if (list.length >= 4)
            list.shift()
        list.push(pinId)
        SettingsService.set("control.pinned", list)
        return true
    }
}
