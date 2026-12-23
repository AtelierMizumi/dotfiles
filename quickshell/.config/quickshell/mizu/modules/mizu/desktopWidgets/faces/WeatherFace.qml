import QtQuick
import qs.services
import qs.modules.common.glass
import "../../../common/functions/WeatherWords.js" as WeatherWords
import "WeatherRows.js" as Rows

// Compact ColorOS-inspired glass weather card (392 x 176): current temp, condition,
// rain advice and next 6 hours. Single-pass GlassPane, no sticker borders.
Item {
    id: root

    required property var source
    readonly property string lang: SettingsService.get("system.language") === "en" ? "en" : "vi"
    readonly property var hours: Rows.next(source.hourly || [], new Date(), 6)
    readonly property string rainNote: Rows.advice(source.hourly || [], new Date(), lang)
    readonly property string desc: WeatherWords.say(source.conditionText || "", lang !== "en")

    implicitWidth: 392
    implicitHeight: 176
    width: 392
    height: 176

    GlassPane {
        anchors.fill: parent
        radius: 26
        tint: Qt.alpha(Glass.base, Glass.deepAlpha)

        Column {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Top row: icon + temp + city/condition + advice
            Row {
                width: parent.width
                height: 62
                spacing: 14

                GlassIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.source.iconName || "cloud"
                    size: 40
                    color: Glass.ink
                }
                GlassText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.source.temperatureText || "--°"
                    size: 42
                    strong: true
                    digits: true
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 140
                    spacing: 2

                    GlassText {
                        width: parent.width
                        text: root.desc || (root.source.loading ? (root.lang === "en" ? "Loading…" : "Đang tải…") : "—")
                        size: Glass.textTitle
                        strong: true
                        elide: Text.ElideRight
                    }
                    GlassText {
                        width: parent.width
                        text: root.rainNote !== "" ? root.rainNote : (root.source.areaText || "")
                        size: Glass.textSmall
                        soft: root.rainNote === ""
                        color: root.rainNote !== "" ? Glass.blue : Glass.inkSoft
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.alpha(Glass.ink, 0.10)
            }

            // Bottom row: 6-hour forecast strip
            Row {
                width: parent.width
                height: 54
                spacing: 6

                Repeater {
                    model: root.hours.length > 0 ? root.hours : [{ hour: "--", icon: "cloud", temp: "--" }]
                    Column {
                        required property var modelData
                        width: root.hours.length > 0 ? (parent.width - (root.hours.length - 1) * 6) / root.hours.length : parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        GlassText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.hour
                            size: Glass.textSmall
                            soft: true
                            digits: true
                        }
                        GlassIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: modelData.icon || "cloud"
                            size: 18
                            color: Glass.ink
                        }
                        GlassText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.temp === "--" || modelData.temp === "" ? "--" : (String(modelData.temp) + "°")
                            size: Glass.textSmall
                            strong: true
                            digits: true
                        }
                    }
                }
            }
        }
    }
}
