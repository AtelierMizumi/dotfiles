import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 stepper row with rounded [ - | value | + ] control and
// unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string icon: ""
    property string label: ""
    property string detail: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property int decimals: 0
    property string suffix: ""
    property real specialValue: NaN
    property string specialText: ""
    property string settingKey: ""
    property real tileWidth: 0
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []

    signal moved(real value)
    signal advancedRequested()

    width: parent ? parent.width : 560
    implicitWidth: width
    implicitHeight: detail !== "" ? 68 : 56
    height: implicitHeight

    function nudge(dir) {
        const v = Math.max(root.from, Math.min(root.to, Number((root.value + dir * root.step).toFixed(6))))
        if (v !== root.value)
            root.moved(v)
    }

    readonly property string valueText: (!isNaN(specialValue) && Math.abs(value - specialValue) < 1e-6 && specialText !== "")
        ? specialText : value.toFixed(decimals) + suffix

    readonly property bool isModified: root.settingKey !== "" && SettingsService.isModified(root.settingKey)

    function openContext(mx, my) {
        SettingsLook.openContextFor(root, mx, my, {
            title: root.label,
            settingKey: root.settingKey,
            copyValue: root.copyValue !== "" ? root.copyValue : root.valueText,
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

    Row {
        anchors { left: parent.left; right: stepperPill.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 14

        Rectangle {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: SettingsLook.pill(root.dark)
            antialiasing: true

            MaterialIcon {
                anchors.centerIn: parent
                name: root.icon
                size: 18
                color: SettingsLook.ink(root.dark)
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (root.icon !== "" ? 46 : 0)
            spacing: 2

            Row {
                spacing: 6
                Text {
                    elide: Text.ElideRight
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

    Rectangle {
        id: stepperPill
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 148
        height: 36
        radius: 18
        color: SettingsLook.pill(root.dark)
        border.width: 1
        border.color: SettingsLook.hairline(root.dark)
        antialiasing: true

        component StepBtn: Rectangle {
            id: btn
            property string glyph: ""
            property bool enabledStep: true
            signal stepped()

            width: 36
            height: 36
            radius: 18
            color: btnArea.pressed ? SettingsLook.pillHover(root.dark) : "transparent"
            opacity: btn.enabledStep ? 1 : 0.35

            MaterialIcon {
                anchors.centerIn: parent
                name: btn.glyph
                size: 19
                color: SettingsLook.ink(root.dark)
            }

            Timer {
                id: repTimer
                interval: 90
                repeat: true
                onTriggered: if (btn.enabledStep) btn.stepped()
            }

            Timer {
                id: holdTimer
                interval: 380
                onTriggered: repTimer.start()
            }

            MouseArea {
                id: btnArea
                anchors.fill: parent
                enabled: btn.enabledStep
                cursorShape: Qt.PointingHandCursor
                onPressed: {
                    btn.stepped()
                    holdTimer.restart()
                }
                onReleased: { holdTimer.stop(); repTimer.stop() }
                onCanceled: { holdTimer.stop(); repTimer.stop() }
            }
        }

        StepBtn {
            anchors.left: parent.left
            glyph: "remove"
            enabledStep: root.value > root.from + 1e-6
            onStepped: root.nudge(-1)
        }

        Text {
            anchors.centerIn: parent
            text: root.valueText
            color: SettingsLook.ink(root.dark)
            font.family: SettingsLook.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        StepBtn {
            anchors.right: parent.right
            glyph: "add"
            enabledStep: root.value < root.to - 1e-6
            onStepped: root.nudge(1)
        }
    }
}
