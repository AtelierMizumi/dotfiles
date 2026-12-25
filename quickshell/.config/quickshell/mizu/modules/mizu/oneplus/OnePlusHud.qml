import QtQuick
import qs.services
import qs.modules.common.widgets

// What the side keys did, on the display beside them: the volume, or the alert slider's new setting.
Item {
    id: root

    required property var phone
    required property var keys
    readonly property var source: phone.source

    Connections {
        target: root.keys
        function onVolumeShown() { loud.showing = true; hide.restart() }
        function onAlertsShown() { quiet.showing = true; hide.restart() }
    }
    Timer { id: hide; interval: 1500; onTriggered: { loud.showing = false; quiet.showing = false } }

    Rectangle {
        id: loud
        property bool showing: false
        x: parent.width - 62
        y: 168
        width: 48
        height: 216
        radius: 24
        color: Qt.rgba(0.08, 0.09, 0.12, 0.92)
        opacity: showing ? 1 : 0
        visible: opacity > 0
        transform: Translate { x: loud.showing ? 0 : 30; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Item {
            anchors { fill: parent; margins: 5 }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(width, parent.height * Math.min(100, root.source.speakerVolume) / 100)
                radius: width / 2
                color: OneLook.active
                Behavior on height { NumberAnimation { duration: 120 } }
            }
            MaterialIcon { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
                name: root.source.speakerOn && root.source.speakerVolume > 0 ? "volume_up" : "volume_off"; size: 22; fill: 1; color: OneLook.ink }
        }
    }

    Rectangle {
        id: quiet
        property bool showing: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: showing ? 48 : 20
        width: line.width + 44
        height: 46
        radius: 23
        color: Qt.rgba(0.08, 0.09, 0.12, 0.92)
        opacity: showing ? 1 : 0
        visible: opacity > 0
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 9
            MaterialIcon { name: root.source.notificationsOn ? "notifications_active" : "do_not_disturb_on"; size: 21; fill: 1; color: root.source.notificationsOn ? OneLook.ink : OneLook.one }
            OneText { anchors.verticalCenter: parent.verticalCenter; text: root.source.notificationsOn ? OneLook.t("Notifications on", "Bật thông báo") : OneLook.t("Do Not Disturb", "Không làm phiền"); strong: true }
        }
    }
}
