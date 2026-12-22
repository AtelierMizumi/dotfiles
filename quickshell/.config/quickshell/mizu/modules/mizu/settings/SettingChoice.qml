import QtQuick
import Quickshell
import qs.services
import qs.modules.common

// ColorOS 17 option chooser row: label/sublabel on top, clean wrapping rounded pills below,
// with unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string label: ""
    property string sublabel: ""
    property var options: []
    property string current: ""
    property real labelWidth: 196
    property string settingKey: ""
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []

    signal picked(string id)
    signal advancedRequested()

    width: parent ? parent.width : 560
    implicitWidth: width
    implicitHeight: col.implicitHeight + 16
    height: implicitHeight

    readonly property bool isModified: root.settingKey !== "" && SettingsService.isModified(root.settingKey)

    function openContext(mx, my) {
        SettingsLook.openContextFor(root, mx, my, {
            title: root.label,
            settingKey: root.settingKey,
            copyValue: root.copyValue !== "" ? root.copyValue : root.current,
            pinId: root.pinId,
            advancedLabel: root.advancedLabel,
            customActions: root.customActions,
            onAdvanced: root.advancedLabel !== "" ? () => root.advancedRequested() : null
        })
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        pressAndHoldInterval: 450
        onClicked: mouse => root.openContext(mouse.x, mouse.y)
        onPressAndHold: mouse => root.openContext(mouse.x, mouse.y)
    }

    Column {
        id: col
        y: 8
        width: parent.width
        spacing: 10

        Column {
            width: parent.width
            spacing: 2

            Row {
                spacing: 6
                Text {
                    text: root.label
                    color: SettingsLook.ink(root.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }
                Rectangle {
                    visible: root.isModified
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: SettingsLook.accent
                }
            }

            Text {
                visible: root.sublabel !== ""
                width: parent.width
                text: root.sublabel
                color: SettingsLook.inkSub(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
        }

        Flow {
            width: parent.width
            spacing: 8

            Repeater {
                model: root.options

                delegate: SettingChip {
                    required property var modelData

                    label: modelData.label || ""
                    icon: modelData.icon || ""
                    swatch: modelData.swatch || []
                    glyphEdge: modelData.edge || ""
                    glyphVariant: modelData.variant || ""
                    selected: root.current === modelData.id
                    capH: 36
                    fontSize: 13
                    onClicked: root.picked(modelData.id)
                }
            }
        }
    }
}
