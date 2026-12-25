import QtQuick
import qs.modules.common.glass

// ColorOS' lit glass: a faint fill, a rim, and light under the finger. `lively` ones can be pressed.
Rectangle {
    id: root

    property bool on: false
    property bool lively: true
    signal tapped()
    signal held()      // a long press or a right click: the details

    color: on ? OneLook.active : OneLook.glass
    scale: hit.pressed ? Glass.pressed : 1
    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { Bounce { down: hit.pressed } }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Qt.rgba(1, 1, 1, hit.pressed ? 0.16 : 0)
        border { width: 1; color: OneLook.rim }
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: root.lively
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton ? root.held() : root.tapped()
        onPressAndHold: root.held()
    }
}
