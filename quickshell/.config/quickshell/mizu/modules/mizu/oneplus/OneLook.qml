pragma Singleton
import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.glass

// ColorOS' look: light ink over a dark blurred wallpaper in both colour modes, and one blue that leans towards the
// wallpaper's accent.
QtObject {
    readonly property color ink: "#ffffff"
    readonly property color inkSoft: Qt.rgba(1, 1, 1, 0.80)
    readonly property color inkFaint: Qt.rgba(1, 1, 1, 0.65)
    readonly property color glass: Qt.rgba(1, 1, 1, 0.17)
    readonly property color rim: Qt.rgba(1, 1, 1, 0.20)
    readonly property color tile: "#fbfbfc"
    readonly property color tileInk: "#3a4252"
    readonly property color dark: "#10131a"      // behind the wallpaper while it loads
    readonly property color one: Glass.clockOne
    readonly property color stop: "#d8322f"      // shutting down
    readonly property color active: Qt.tint("#1b6fe6", Qt.alpha(Qt.hsva(Tokens.accent.hsvHue, Math.min(Tokens.accent.hsvSaturation, 0.62), 0.9, 1), 0.18))
    readonly property string sans: Theme.fontFamily
    readonly property string clock: "Adwaita Sans"     // Inter: every weight, and the nearest here to OnePlus Sans
    readonly property bool vi: SettingsService.get("system.language") !== "en"

    function t(english, vietnamese) { return vi ? vietnamese : english }

    // An EQ preset by its label (ToggleParse.js, `eq`).
    function preset(label) { return vi ? label.replace("No EQ", "Không EQ").replace("Unbalanced", "không bù") : label }

    function day(date) {
        if (!vi)
            return Qt.locale("en_GB").toString(date, "ddd, d MMM")
        return ["CN", "Th 2", "Th 3", "Th 4", "Th 5", "Th 6", "Th 7"][date.getDay()] + ", " + date.getDate() + " thg " + (date.getMonth() + 1)
    }

    // The same in full, for where there is room.
    function longDay(date) {
        if (!vi)
            return Qt.locale("en_GB").toString(date, "dddd, d MMMM")
        return ["Chủ nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"][date.getDay()] + ", " + date.getDate() + " tháng " + (date.getMonth() + 1)
    }
}
