import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 full-width toggle row with pill switch, subtle press feedback,
// and unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string icon: ""
    property string label: ""
    property string detail: ""
    property bool checked: false
    property string badgeColor: ""
    property string settingKey: ""
    property real tileWidth: 0
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []

    signal toggled()
    signal advancedRequested()

    width: parent ? parent.width : 560
    implicitWidth: width
    implicitHeight: detail !== "" ? 68 : 56
    height: implicitHeight

    function openContext(mx, my) {
        SettingsLook.openContextFor(root, mx, my, {
            title: root.label,
            settingKey: root.settingKey,
            copyValue: root.copyValue !== "" ? root.copyValue : (root.checked ? "true" : "false"),
            pinId: root.pinId,
            advancedLabel: root.advancedLabel,
            customActions: root.customActions,
            onAdvanced: root.advancedLabel !== "" ? () => root.advancedRequested() : null
        })
    }

    readonly property bool isModified: root.settingKey !== "" && SettingsService.isModified(root.settingKey)

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -10
        anchors.rightMargin: -10
        radius: 14
        color: area.pressed ? SettingsLook.pillHover(root.dark) : (area.containsMouse ? SettingsLook.cardHover(root.dark) : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    Row {
        anchors { left: parent.left; right: toggleSwitch.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 14

        Rectangle {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: root.badgeColor !== "" ? root.badgeColor : SettingsLook.pill(root.dark)
            antialiasing: true

            MaterialIcon {
                anchors.centerIn: parent
                name: root.icon
                size: 18
                fill: root.checked ? 1 : 0
                color: root.badgeColor !== "" ? SettingsLook.white : (root.checked ? SettingsLook.accent : SettingsLook.ink(root.dark))
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (root.icon !== "" ? 46 : 0)
            spacing: 2

            Row {
                spacing: 6
                width: parent.width

                Text {
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, parent.width - (modDot.visible ? 14 : 0))
                    text: root.label
                    color: SettingsLook.ink(root.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }

                Rectangle {
                    id: modDot
                    visible: root.isModified
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: SettingsLook.accent
                }
            }

            Text {
                visible: root.detail !== ""
                width: parent.width
                elide: Text.ElideRight
                text: root.detail
                color: SettingsLook.inkSub(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: 12
            }
        }
    }

    // ColorOS 17 pill switch (48x28)
    Rectangle {
        id: toggleSwitch
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 48
        height: 28
        radius: 14
        color: root.checked ? SettingsLook.accent : SettingsLook.switchOff(root.dark)
        antialiasing: true

        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Rectangle {
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            width: 22
            height: 22
            radius: 11
            color: SettingsLook.white
            antialiasing: true

            Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        pressAndHoldInterval: 450
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.openContext(mouse.x, mouse.y)
            else
                root.toggled()
        }
        onPressAndHold: mouse => root.openContext(mouse.x, mouse.y)
    }
}
