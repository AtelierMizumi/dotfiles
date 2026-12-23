import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.modules.common.glass

// One tray icon: click, middle click, right click for its menu, wheel. The app decides what they do.
Item {
    id: root
    property var item: null
    required property var bar

    width: 26
    height: 26

    IconImage {
        anchors.centerIn: parent
        implicitSize: 18
        source: root.item ? root.item.icon : ""
        opacity: area.containsMouse ? 1 : 0.92
    }
    // Something in the app wants to be seen.
    Rectangle {
        visible: root.item !== null && root.item.status === Status.NeedsAttention
        x: 18; y: 3
        width: 6; height: 6; radius: 3
        color: Glass.clockOne
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => { if (root.item) root.bar.trayPopups.handleClick(root.item, mouse.button, root, false) }
        onWheel: wheel => { if (root.item) root.bar.trayPopups.handleScroll(root.item, wheel.angleDelta.y, false) }
        Accessible.role: Accessible.Button
        Accessible.name: root.item ? (root.item.tooltipTitle || root.item.title || root.item.id) : ""
    }
}
