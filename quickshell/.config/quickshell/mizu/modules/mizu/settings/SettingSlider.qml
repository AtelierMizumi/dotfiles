import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.phone

// ColorOS 17 thick pill slider with inner icon, smooth pointer drag, wheel nudge,
// and unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string label: ""
    property string sublabel: ""
    property string icon: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property int decimals: 0
    property string suffix: ""
    property real specialValue: NaN
    property string specialText: ""
    property string badgeText: ""
    property string settingKey: ""
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []
    property var onResetAction: null

    signal moved(real value)
    signal advancedRequested()

    width: parent ? parent.width : 560
    implicitWidth: width
    implicitHeight: 78
    height: implicitHeight

    property bool dragging: false
    property real dragValue: 0
    readonly property real shownValue: dragging ? dragValue : value
    readonly property real ratio: to > from ? Math.max(0, Math.min(1, (shownValue - from) / (to - from))) : 0

    function snap(v) {
        const s = Math.max(1e-6, root.step)
        const n = Math.round((v - root.from) / s) * s + root.from
        return Math.max(root.from, Math.min(root.to, Number(n.toFixed(6))))
    }

    readonly property string valueText: (!isNaN(specialValue) && Math.abs(shownValue - specialValue) < 1e-6 && specialText !== "")
        ? specialText : shownValue.toFixed(decimals) + suffix

    readonly property bool isModified: root.settingKey !== "" && SettingsService.isModified(root.settingKey)

    function openContext(mx, my) {
        SettingsLook.openContextFor(root, mx, my, {
            title: root.label,
            settingKey: root.settingKey,
            copyValue: root.copyValue !== "" ? root.copyValue : (root.label + ": " + root.valueText),
            pinId: root.pinId,
            advancedLabel: root.advancedLabel,
            customActions: root.customActions,
            onAdvanced: root.advancedLabel !== "" ? () => root.advancedRequested() : null,
            onReset: root.onResetAction
        })
    }

    Item {
        id: header
        width: parent.width
        height: 26
        y: 6

        Row {
            anchors { left: parent.left; right: valueLabel.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 8

            Text {
                elide: Text.ElideRight
                text: root.label
                color: SettingsLook.ink(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: 15
                font.weight: Font.Medium
            }

            Rectangle {
                visible: root.badgeText !== ""
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: badgeTxt.implicitWidth + 12
                radius: 9
                color: SettingsLook.pill(root.dark)

                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: root.badgeText
                    color: SettingsLook.inkSub(root.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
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
            id: valueLabel
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: root.valueText
            color: root.dragging ? SettingsLook.accent : SettingsLook.inkSub(root.dark)
            font.family: SettingsLook.font
            font.pixelSize: 14
            font.weight: root.dragging ? Font.DemiBold : Font.Medium
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            pressAndHoldInterval: 450
            onClicked: mouse => root.openContext(mouse.x, mouse.y)
            onPressAndHold: mouse => root.openContext(mouse.x, mouse.y)
        }
    }

    // ColorOS 17 thick pill slider track (height 34, radius 17)
    Item {
        id: slot
        y: 38
        width: parent.width
        height: 34

        Rectangle {
            id: track
            anchors.fill: parent
            radius: height / 2
            color: SettingsLook.track(root.dark)
            clip: true
            antialiasing: true

            Rectangle {
                height: parent.height
                width: root.ratio <= 0.001 ? 0 : Math.max(height, parent.width * root.ratio)
                radius: height / 2
                color: SettingsLook.accent
                antialiasing: true

                Behavior on width {
                    enabled: !root.dragging
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }
            }

            MaterialIcon {
                visible: root.icon !== ""
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                name: root.icon
                size: 18
                fill: 1
                color: root.ratio > 0.06 ? SettingsLook.white : SettingsLook.inkSub(root.dark)
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const dir = event.angleDelta.y > 0 ? 1 : -1
                const v = root.snap(root.value + dir * root.step)
                if (v !== root.value)
                    root.moved(v)
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            pressAndHoldInterval: 500
            preventStealing: true

            function setFromX(mx) {
                const p = Math.max(0, Math.min(1, mx / Math.max(1, slot.width)))
                const v = root.snap(root.from + p * (root.to - root.from))
                root.dragValue = v
                root.moved(v)
                PanelActivity.touch()
            }

            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) {
                    root.openContext(mouse.x, mouse.y + slot.y)
                    return
                }
                root.dragValue = root.value
                root.dragging = true
                setFromX(mouse.x)
            }
            onPositionChanged: mouse => {
                if (root.dragging)
                    setFromX(mouse.x)
            }
            onReleased: root.dragging = false
            onCanceled: root.dragging = false
            onPressAndHold: mouse => {
                if (!root.dragging)
                    root.openContext(mouse.x, mouse.y + slot.y)
            }
        }
    }
}
