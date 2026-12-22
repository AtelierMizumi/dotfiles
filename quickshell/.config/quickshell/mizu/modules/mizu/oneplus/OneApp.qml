import QtQuick
import Quickshell
import Quickshell.Widgets

// An app on the home screen, in the dock or in the list of all apps.
Item {
    id: root

    required property var entry        // one of AppSource's entries
    property var appSource: null
    property bool named: true
    property bool picked: false
    signal launched(var app)

    readonly property string picture: entry && appSource ? appSource.iconFor(entry.icon) : ""

    width: 98
    height: named ? 88 : 62

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 62
        height: 62
        radius: 19
        color: OneLook.tile
        border { width: root.picked ? 3 : 0; color: OneLook.active }
        scale: tap.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 3 } }

        IconImage {
            anchors.centerIn: parent
            implicitSize: 42
            asynchronous: true
            visible: root.picture !== ""
            source: root.picture
        }

        OneText {
            anchors.centerIn: parent
            visible: root.picture === ""
            text: root.entry ? root.entry.name.charAt(0).toUpperCase() : ""
            size: 28
            strong: true
            color: OneLook.tileInk
        }

        MouseArea {
            id: tap
            anchors.fill: parent
            onClicked: root.launched(root.entry.app)
        }
    }

    OneText {
        visible: root.named
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 92
        horizontalAlignment: Text.AlignHCenter
        text: root.entry ? root.entry.name : ""
        size: 13
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.35)
    }
}
