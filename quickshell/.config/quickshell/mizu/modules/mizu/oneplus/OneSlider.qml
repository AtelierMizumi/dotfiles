import QtQuick
import Quickshell.Widgets
import qs.modules.common.widgets

// A tall slider, 0..100. It shows what it was dragged to at once and follows `value` otherwise.
Item {
    id: root

    property string icon: ""
    property real value: 0
    signal moved(real percent)
    signal held()

    property real dragged: 0
    readonly property real level: (hit.pressed ? dragged : value) / 100

    width: 86
    height: 183

    ClippingRectangle {
        anchors.fill: parent
        radius: 34
        color: OneLook.glass

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * root.level
            color: Qt.rgba(1, 1, 1, 0.92)
        }
    }

    Rectangle { anchors.fill: parent; radius: 34; color: "transparent"; border { width: 1; color: OneLook.rim } }

    MaterialIcon {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 }
        name: root.icon
        size: 27
        fill: 1
        color: root.level > 0.2 ? OneLook.tileInk : OneLook.ink
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function set(y) {
            root.dragged = Math.max(0, Math.min(100, 100 * (1 - y / height)))
            root.moved(root.dragged)
        }
        onPressed: mouse => {
            root.dragged = root.value
            mouse.button === Qt.RightButton ? root.held() : set(mouse.y)
        }
        onPositionChanged: mouse => { if (pressedButtons & Qt.LeftButton) set(mouse.y) }
        onWheel: wheel => root.moved(Math.max(0, Math.min(100, root.value + (wheel.angleDelta.y > 0 ? 5 : -5))))
    }
}
