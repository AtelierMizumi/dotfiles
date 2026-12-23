import QtQuick
import qs.modules.common.glass

// Wi-Fi and Bluetooth: a long pill with a disc that is white while it is on.
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string detail: ""
    property bool on: false
    property bool lent: false              // its panel is open
    readonly property alias face: root
    signal tapped()
    signal held()

    width: 184
    height: 84
    scale: press.down ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: press.down ? Glass.pressMs : Glass.openMs / 2; easing.type: press.down ? Easing.OutCubic : Easing.OutBack; easing.overshoot: Glass.overshoot } }

    GlassPane {
        anchors.fill: parent
        radius: 42
        continuous: false
        tint: press.containsMouse ? Glass.fillHover : Glass.fill
        Behavior on tint { ColorAnimation { duration: Glass.pressMs } }
    }
    Rectangle {
        x: 12
        y: 12
        width: 60
        height: 60
        radius: 30
        color: root.on ? Glass.active : Glass.fillHover
        opacity: root.lent ? 0.35 : 1
        Behavior on color { ColorAnimation { duration: Glass.fadeMs } }
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        GlassIcon { anchors.centerIn: parent; name: root.icon; size: 28; color: root.on ? Glass.blue : Glass.ink }
    }
    GlassText { x: 84; y: 21; width: 90; text: root.title; strong: true }
    Slot { x: 84; y: 43; width: 90; text: root.detail; size: Glass.textSmall; soft: true; fades: true }
    FocusMark { shown: press.activeFocus; radius: 46 }

    PressArea {
        id: press
        anchors.fill: parent
        holdMs: Glass.holdMs
        cursorShape: Qt.PointingHandCursor
        onTapped: root.tapped()
        onHeld: root.held()
        Accessible.role: Accessible.CheckBox
        Accessible.name: root.title
        Accessible.checked: root.on
        Accessible.onPressAction: root.tapped()
    }
}
