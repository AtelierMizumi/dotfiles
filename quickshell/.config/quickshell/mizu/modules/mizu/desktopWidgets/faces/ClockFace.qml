import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// The time, straight on the wallpaper: thin, large, with OnePlus' red 1 (white where the wallpaper is red itself). Drawn
// once a minute.
Item {
    id: root
    required property date now
    readonly property string digits: Qt.formatTime(root.now, ClockService.use24h ? "HH:mm" : "h:mm")
    readonly property bool redWall: Glass.base.hslSaturation > 0.25 && (Glass.base.hslHue < 0.09 || Glass.base.hslHue > 0.91)

    Cloud { x: 26; y: 34; width: 400; height: 160 }

    Row {
        id: line
        x: 0; y: 0
        Repeater {
            model: root.digits.length
            Text {
                required property int index
                readonly property string sign: root.digits.charAt(index)
                // The digits stand in places of their own, so a 1 does not pull the others together.
                width: sign === ":" ? 52 : 104
                height: 178
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: sign
                textFormat: Text.PlainText
                color: sign === "1" && !root.redWall ? Glass.clockOne : Glass.ink
                font { family: Glass.font; pixelSize: 180; variableAxes: ({ "wght": 240, "opsz": 32 }) }
            }
        }
    }
    GlassText {
        x: 12; y: 180
        text: OneLook.longDay(root.now) + (ClockService.use24h ? "" : (root.now.getHours() < 12 ? ", AM" : ", PM"))
        size: 22
    }
}
