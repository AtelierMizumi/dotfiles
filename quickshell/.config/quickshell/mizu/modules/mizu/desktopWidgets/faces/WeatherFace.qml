import QtQuick
import qs.services
import qs.modules.common.glass
import "../../../common/functions/WeatherWords.js" as Words
import "WeatherRows.js" as Rows

Item {
    id: root
    required property var source
    readonly property bool vi: SettingsService.get("system.language") !== "en"
    readonly property bool known: root.source.temperatureText !== ""
    readonly property var hours: Rows.next(root.source.hourly, 6, root.vi)
    readonly property string sky: root.known ? Words.say(root.source.conditionText, root.vi)
        : (root.source.loading ? Glass.t("Asking for the weather", "Đang hỏi thời tiết") : Glass.t("No weather yet", "Chưa có thời tiết"))
    readonly property string advice: Rows.advice(root.source.hourly, root.vi)
    // An old reading stays, and says how old it is.
    readonly property string age: String(root.source.updatedText).replace("Updated", Glass.t("As of", "Lúc"))
    readonly property string second: !root.known ? Glass.t("Double click to try again", "Bấm đúp để thử lại") : (root.source.failed ? root.age : (root.advice || root.source.areaText))

    component Sky: GlassIcon { color: Rows.sunny(name) ? Glass.sun : Glass.ink }

    Sky { x: 22; y: 20; name: root.source.iconName; size: 44 }
    Slot {
        x: 78; y: 19
        widest: "-88°C"
        text: root.known ? root.source.temperatureText : "--°"
        size: 36
    }
    Column {
        anchors { right: parent.right; rightMargin: 24 }
        y: 22
        width: 170
        spacing: 3
        GlassText { width: parent.width; horizontalAlignment: Text.AlignRight; text: root.sky; strong: true }
        GlassText { width: parent.width; horizontalAlignment: Text.AlignRight; text: root.second; size: Glass.textSmall; soft: true }
    }

    // Six places, whether the hours are known or not.
    Repeater {
        model: 6
        Item {
            id: hour
            required property int index
            readonly property var it: root.hours[index] ?? { hour: "", icon: "", temp: "" }
            readonly property real cell: (root.width - 32) / 6
            x: Math.round(16 + index * cell); y: 84
            width: Math.round(cell); height: 76
            GlassText { anchors.horizontalCenter: parent.horizontalCenter; y: 0; text: hour.it.hour; size: Glass.textSmall; soft: true; digits: true }
            Sky { anchors.horizontalCenter: parent.horizontalCenter; y: 23; name: hour.it.icon; size: 24 }
            GlassText { anchors.horizontalCenter: parent.horizontalCenter; y: 54; text: hour.it.temp; digits: true }
        }
    }
}
