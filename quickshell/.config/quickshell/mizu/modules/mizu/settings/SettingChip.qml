import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.quickPanel

// ColorOS 17 rounded pill chip: used in SettingChoice, jump chips, and compact metadata badges.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string label: ""
    property string icon: ""
    property var swatch: []
    property string glyphEdge: ""
    property string glyphVariant: ""
    property bool selected: false
    property real minWidth: 0
    property real capH: 38
    property real fontSize: 13

    signal clicked()

    readonly property bool hovered: area.containsMouse
    readonly property real capW: Math.max(minWidth, row.implicitWidth + 28)

    implicitWidth: capW
    implicitHeight: capH

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.selected
            ? SettingsLook.accent
            : (area.pressed ? SettingsLook.pillHover(root.dark) : (root.hovered ? SettingsLook.pillHover(root.dark) : SettingsLook.pill(root.dark)))
        border.width: root.selected ? 0 : 1
        border.color: SettingsLook.hairline(root.dark)
        scale: area.pressed ? 0.96 : 1
        antialiasing: true

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on scale { NumberAnimation { duration: 90 } }

        readonly property color inkColor: root.selected ? SettingsLook.white : SettingsLook.ink(root.dark)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 7

            MaterialIcon {
                visible: root.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                size: 17
                name: root.icon
                fill: root.selected ? 1 : 0
                color: parent.parent.inkColor
            }

            ScreenGlyph {
                visible: root.glyphEdge !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 18
                edge: root.glyphEdge !== "" ? root.glyphEdge : "top"
                variant: root.glyphVariant
                color: parent.parent.inkColor
            }

            Item {
                visible: root.swatch.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 14 + Math.max(0, root.swatch.length - 1) * 9
                height: 14

                Repeater {
                    model: root.swatch
                    delegate: Rectangle {
                        required property color modelData
                        required property int index
                        x: index * 9
                        width: 14
                        height: 14
                        radius: 7
                        color: modelData
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.20)
                        antialiasing: true
                    }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.label
                color: parent.parent.inkColor
                font.family: SettingsLook.font
                font.pixelSize: root.fontSize
                font.weight: root.selected ? Font.DemiBold : Font.Medium
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
