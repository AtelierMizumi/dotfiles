import QtQuick
import qs.modules.common.glass

// A place in an island's top line that can be pressed. Its width is whatever it is given: it does not follow its content.
Item {
    id: root

    default property alias content: inner.data
    property string name: ""               // for screen readers
    property bool lit: false               // its panel is open
    readonly property bool hovered: press.containsMouse
    signal tapped()
    signal wheeled(int direction)

    height: 32
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: press.down ? Glass.fillHover : (press.containsMouse || root.lit ? Glass.fill : "transparent")
        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
    }
    Item { id: inner; anchors.fill: parent }
    FocusMark { shown: press.activeFocus; radius: 18; anchors.margins: -1 }
    PressArea {
        id: press
        anchors.fill: parent
        holds: false
        cursorShape: Qt.PointingHandCursor
        onTapped: root.tapped()
        onWheel: wheel => root.wheeled(wheel.angleDelta.y > 0 ? 1 : -1)
        Accessible.role: Accessible.Button
        Accessible.name: root.name
        Accessible.onPressAction: root.tapped()
    }
}
