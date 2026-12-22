import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 navigation/action row with icon badge, title, detail/value, trailing chevron,
// and unified long-press / right-click context menu support.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property string icon: ""
    property string label: ""
    property string detail: ""
    property bool busy: false
    property bool compact: false
    property string badgeColor: ""
    property string settingKey: ""
    property real tileWidth: 0
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property var customActions: []

    signal activated()
    signal advancedRequested()

    width: parent ? parent.width : 560
    implicitWidth: compact ? 150 : width
    implicitHeight: compact ? 40 : (detail !== "" ? 64 : 54)
    height: implicitHeight

    function openContext(mx, my) {
        SettingsLook.openContextFor(root, mx, my, {
            title: root.label,
            settingKey: root.settingKey,
            copyValue: root.copyValue !== "" ? root.copyValue : (root.detail !== "" ? root.detail : root.label),
            pinId: root.pinId,
            advancedLabel: root.advancedLabel,
            customActions: root.customActions,
            onAdvanced: root.advancedLabel !== "" ? () => root.advancedRequested() : null
        })
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: root.compact ? 0 : -10
        anchors.rightMargin: root.compact ? 0 : -10
        radius: root.compact ? height / 2 : 14
        color: area.pressed
            ? SettingsLook.pillHover(root.dark)
            : (area.containsMouse ? SettingsLook.cardHover(root.dark) : (root.compact ? SettingsLook.pill(root.dark) : "transparent"))
        border.width: root.compact ? 1 : 0
        border.color: SettingsLook.hairline(root.dark)
        antialiasing: true
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    Row {
        anchors { left: parent.left; leftMargin: root.compact ? 14 : 0; right: chevron.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 14

        Rectangle {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: root.compact ? 22 : 32
            height: root.compact ? 22 : 32
            radius: width / 2
            color: root.badgeColor !== "" ? root.badgeColor : (root.compact ? "transparent" : SettingsLook.pill(root.dark))
            antialiasing: true

            MaterialIcon {
                anchors.centerIn: parent
                name: root.icon
                size: root.compact ? 18 : 18
                color: root.badgeColor !== "" ? SettingsLook.white : (root.busy ? SettingsLook.accent : SettingsLook.ink(root.dark))
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (root.icon !== "" ? (root.compact ? 34 : 46) : 0)
            spacing: 2

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.label
                color: root.busy ? SettingsLook.accent : SettingsLook.ink(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: root.compact ? 13 : 15
                font.weight: Font.Medium
            }

            Text {
                visible: !root.compact && root.detail !== ""
                width: parent.width
                elide: Text.ElideRight
                text: root.detail
                color: SettingsLook.inkSub(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: 12
            }
        }
    }

    MaterialIcon {
        id: chevron
        visible: !root.compact
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        name: root.busy ? "progress_activity" : "chevron_right"
        size: 20
        color: SettingsLook.inkFaint(root.dark)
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
                root.activated()
        }
        onPressAndHold: mouse => root.openContext(mouse.x, mouse.y)
    }
}
