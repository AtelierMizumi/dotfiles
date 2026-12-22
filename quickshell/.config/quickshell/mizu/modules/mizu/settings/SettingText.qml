import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 text input row with rounded field, focus accent border, clear button,
// and unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string label: ""
    property string sublabel: ""
    property string value: ""
    property string placeholder: ""
    property bool clearable: true
    property real labelWidth: 196
    property string settingKey: ""
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []

    signal submitted(string text)
    signal cleared()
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
            copyValue: root.copyValue !== "" ? root.copyValue : input.text,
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
        spacing: 8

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

        Row {
            width: parent.width
            spacing: 8

            Rectangle {
                id: field
                width: parent.width - (root.clearable ? 44 : 0)
                height: 40
                radius: 12
                color: SettingsLook.pill(root.dark)
                border.width: input.activeFocus ? 1.5 : 1
                border.color: input.activeFocus ? SettingsLook.accent : SettingsLook.hairline(root.dark)
                antialiasing: true

                MouseArea {
                    anchors.fill: parent
                    onPressed: input.forceActiveFocus()
                }

                TextInput {
                    id: input
                    anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    clip: true
                    selectByMouse: true
                    text: root.value
                    color: SettingsLook.ink(root.dark)
                    selectionColor: SettingsLook.accent
                    selectedTextColor: SettingsLook.white
                    font.family: SettingsLook.font
                    font.pixelSize: 14

                    onAccepted: {
                        root.submitted(input.text.trim())
                        input.focus = false
                    }
                    Keys.onEscapePressed: {
                        input.text = root.value
                        input.focus = false
                    }
                    onActiveFocusChanged: {
                        if (!activeFocus && input.text.trim() !== root.value)
                            root.submitted(input.text.trim())
                    }

                    Text {
                        visible: input.text === "" && !input.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.placeholder
                        color: SettingsLook.inkFaint(root.dark)
                        font: input.font
                    }
                }
            }

            Rectangle {
                visible: root.clearable
                width: 36
                height: 36
                anchors.verticalCenter: parent.verticalCenter
                radius: 18
                color: clearArea.containsMouse ? SettingsLook.pillHover(root.dark) : SettingsLook.pill(root.dark)
                antialiasing: true

                MaterialIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 18
                    color: SettingsLook.inkSub(root.dark)
                }

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        input.text = ""
                        root.cleared()
                    }
                }
            }
        }
    }
}
