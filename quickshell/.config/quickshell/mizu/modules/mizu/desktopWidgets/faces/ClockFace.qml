import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Minimal glass clock straight on the wallpaper: updates once per minute.
// Hour ones digit uses the signature red accent; soft backing keeps legibility on bright wallpapers.
Item {
    id: root

    required property date now
    readonly property bool use24h: SettingsService.flag("time.use24h")
    readonly property string hh: Qt.formatTime(now, use24h ? "HH" : "hh")
    readonly property string mm: Qt.formatTime(now, "mm")
    readonly property string hourTens: hh.charAt(0)
    readonly property string hourOnes: hh.charAt(1)

    implicitWidth: Math.max(digitsRow.implicitWidth, dateText.implicitWidth) + 40
    implicitHeight: digitsRow.implicitHeight + 4 + dateText.implicitHeight + 24

    // Soft borderless backing so light numerals stay crisp over bright anime wallpapers.
    Rectangle {
        anchors.fill: parent
        radius: 32
        color: Qt.alpha(Glass.base, 0.44)
        antialiasing: true
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        Row {
            id: digitsRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 0

            Text {
                text: root.hourTens
                font.family: Glass.font
                font.pixelSize: 124
                font.weight: Font.Light
                color: Glass.ink
                textFormat: Text.PlainText
            }
            Text {
                text: root.hourOnes
                font.family: Glass.font
                font.pixelSize: 124
                font.weight: Font.Light
                color: Glass.red
                textFormat: Text.PlainText
            }
            Text {
                text: ":"
                font.family: Glass.font
                font.pixelSize: 112
                font.weight: Font.Light
                color: Qt.alpha(Glass.ink, 0.65)
                textFormat: Text.PlainText
            }
            Text {
                text: root.mm
                font.family: Glass.font
                font.pixelSize: 124
                font.weight: Font.Light
                color: Glass.ink
                textFormat: Text.PlainText
            }
        }

        GlassText {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            text: OneLook.day(root.now) + (root.use24h ? "" : " · " + Qt.formatTime(root.now, "AP"))
            size: Glass.textTitle
            color: Qt.alpha(Glass.ink, 0.9)
        }
    }
}
