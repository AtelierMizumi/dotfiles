import QtQuick
import Quickshell
import qs.modules.common

// ColorOS 17 grouped section card: a quiet header label above a rounded flat surface
// with a subtle 1px hairline border. Preserves `isSectionCard`, `title`, `icon`,
// `innerWidth`, `accent` and default `content` for SettingsPage search/jump-chips.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property real inset: 18
    property real gap: 10
    property bool flowLayout: false
    default property alias content: bodyFlow.data

    width: parent ? parent.width : 600
    readonly property real innerWidth: card.width - inset * 2
    readonly property bool isSectionCard: true
    property int slot: 0
    readonly property color accent: SettingsLook.accent

    readonly property real headerH: title !== "" ? 28 : 0
    implicitHeight: headerH + card.height
    height: implicitHeight

    Row {
        id: headerRow
        visible: root.title !== ""
        x: 16
        y: 0
        height: 22
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            color: SettingsLook.inkSub(root.dark)
            font.family: SettingsLook.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Text {
            visible: root.subtitle !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: "·  " + root.subtitle
            color: SettingsLook.inkFaint(root.dark)
            font.family: SettingsLook.font
            font.pixelSize: 12
        }
    }

    Rectangle {
        id: card
        y: root.headerH
        width: root.width
        height: bodyFlow.implicitHeight + (root.flowLayout ? root.inset * 2 : 12)
        radius: 22
        color: SettingsLook.card(root.dark)
        border.width: 1
        border.color: SettingsLook.hairline(root.dark)
        antialiasing: true

        Flow {
            id: bodyFlow
            x: root.inset
            y: root.flowLayout ? root.inset : 6
            width: card.width - root.inset * 2
            flow: root.flowLayout ? Flow.LeftToRight : Flow.TopToBottom
            spacing: root.flowLayout ? root.gap : 2
        }
    }
}
