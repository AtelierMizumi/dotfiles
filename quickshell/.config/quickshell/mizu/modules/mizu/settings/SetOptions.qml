import QtQuick
import qs.modules.common.glass

// One of several: pills on a track, or, when there are many, pills that wrap. `options`: [{ id, label }].
Item {
    id: root
    property var options: []
    property string current: ""
    property bool wraps: false
    signal picked(string id)

    implicitWidth: wraps ? 0 : line.width + 8
    implicitHeight: wraps ? flow.height : 42

    component Pill: Rectangle {
        id: pill
        required property var modelData
        readonly property bool on: modelData.id === root.current
        width: Math.max(56, Math.ceil(words.implicitWidth) + 28)
        height: root.wraps ? 38 : 34
        radius: height / 2
        color: on ? Glass.active : (press.containsMouse ? Glass.fillHover : (root.wraps ? Glass.fill : "transparent"))
        scale: press.down ? Glass.pressed : 1
        Behavior on scale { Bounce { down: press.down } }
        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
        GlassText { id: words; anchors.centerIn: parent; text: pill.modelData.label; strong: true; color: pill.on ? Glass.activeInk : Glass.ink }
        FocusMark { shown: press.activeFocus; radius: pill.radius + 2 }
        PressArea {
            id: press
            anchors.fill: parent
            holds: false
            cursorShape: Qt.PointingHandCursor
            onTapped: root.picked(pill.modelData.id)
            Accessible.role: Accessible.RadioButton
            Accessible.name: pill.modelData.label
            Accessible.checked: pill.on
            Accessible.onPressAction: root.picked(pill.modelData.id)
        }
    }

    Rectangle { visible: !root.wraps; anchors.fill: parent; radius: height / 2; color: Glass.fill }
    Row { id: line; visible: !root.wraps; x: 4; y: 4; Repeater { model: root.wraps ? [] : root.options; Pill { } } }
    Flow { id: flow; visible: root.wraps; width: root.width; spacing: 8; Repeater { model: root.wraps ? root.options : []; Pill { } } }
}
