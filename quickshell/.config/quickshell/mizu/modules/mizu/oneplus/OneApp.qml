import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.common.glass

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

    // The one Enter would open.
    GlassPane { anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: -6 }
        visible: root.picked; width: 92; height: root.height + 10; radius: 24; tint: Glass.fillHover }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 62
        height: 62
        radius: 19
        color: OneLook.tile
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
