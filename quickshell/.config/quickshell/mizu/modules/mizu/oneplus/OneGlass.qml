import QtQuick

// ColorOS' lit glass: a faint fill, a rim, and light under the finger. `lively` ones can be pressed.
Rectangle {
    id: root

    property bool on: false
    property bool lively: true
    signal tapped()
    signal held()      // a long press or a right click: the details

    color: on ? OneLook.active : OneLook.glass
    scale: hit.pressed ? 0.95 : 1
    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }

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
