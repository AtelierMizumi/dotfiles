import QtQuick
import qs.services
import qs.modules.common.widgets

// The display switched off with the power key: black, with only the clock, the date and how many notifications wait.
Rectangle {
    id: root

    required property var phone
    property string clock: ""
    property string day: ""

    color: "black"
    opacity: phone.screenOff ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 220 } }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 190
        spacing: 6
        opacity: 0.86
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                model: root.clock.split("")
                Text {
                    required property string modelData
                    text: modelData
                    color: modelData === "1" ? OneLook.one : OneLook.ink
                    font { family: OneLook.tall; pixelSize: 118; weight: Font.Light }
                }
            }
        }
        OneText { anchors.horizontalCenter: parent.horizontalCenter; text: root.day; color: OneLook.inkSoft; size: 17 }
        Item { width: 1; height: 14 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            visible: root.phone.notificationSource.count > 0
            MaterialIcon { name: "notifications"; size: 19; fill: 1; color: OneLook.inkSoft }
            OneText { text: root.phone.notificationSource.count; color: OneLook.inkSoft; size: 16 }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: root.phone.toggleScreen() }
}
