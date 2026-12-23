import QtQuick
import qs.modules.common.glass

// A small round key with a picture: on glass, or bare on a card.
Item {
    id: root

    property string icon: ""
    property string name: ""               // what a screen reader says
    property int size: 22
    property bool bare: false
    property bool on: false
    property alias down: press.down
    signal tapped()

    width: 44
    height: 44
    opacity: enabled ? 1 : 0.4
    scale: press.down ? 0.93 : 1
    Behavior on scale { NumberAnimation { duration: Glass.pressMs; easing.type: Easing.OutCubic } }

    GlassPane {
        anchors.fill: parent
        visible: !root.bare
        radius: Math.min(width, height) / 2
        continuous: false
        tint: root.on ? Glass.active : (press.containsMouse ? Glass.fillHover : Glass.fill)
        Behavior on tint { ColorAnimation { duration: Glass.pressMs } }
    }
    Rectangle { anchors.fill: parent; visible: root.bare && press.containsMouse; radius: Math.min(width, height) / 2; color: Glass.fillHover }
    GlassIcon { anchors.centerIn: parent; name: root.icon; size: root.size; color: root.on ? Glass.blue : Glass.ink }
    FocusMark { shown: press.activeFocus; radius: width / 2 }

    PressArea {
        id: press
        anchors.fill: parent
        holds: false
        cursorShape: Qt.PointingHandCursor
        onTapped: root.tapped()
        Accessible.role: Accessible.Button
        Accessible.name: root.name
        Accessible.onPressAction: root.tapped()
    }
}
