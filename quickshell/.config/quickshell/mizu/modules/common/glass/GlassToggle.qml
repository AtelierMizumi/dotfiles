import QtQuick

// A round control. On: a white disc with a coloured glyph. Off: a faint disc with a white one. `expandable` ones open
// their panel on a hold or a right click and say so with a small mark beside the label.
//
//   GlassToggle { icon: "headphones"; label: "Tai nghe"; on: true; expandable: true; onTapped: ...; onHeld: side.show(this) }
Item {
    id: root

    property string icon: ""
    property string label: ""
    property bool on: false
    property bool expandable: false
    property bool lent: false              // its panel is open: the disc waits, dimmed
    property color tone: Glass.blue
    property int disc: 78
    readonly property alias face: face     // what a GrowPanel grows out of
    signal tapped()
    signal held()

    implicitWidth: Math.max(disc, 90)
    implicitHeight: label === "" ? disc : disc + 27
    opacity: enabled ? 1 : 0.4

    Item {
        id: face
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.disc
        height: root.disc
        scale: press.down ? 0.93 : 1
        opacity: root.lent ? 0.35 : 1
        Behavior on scale { NumberAnimation { duration: press.down ? Glass.pressMs : Glass.openMs / 2; easing.type: press.down ? Easing.OutCubic : Easing.OutBack; easing.overshoot: Glass.overshoot } }
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }

        GlassPane {
            anchors.fill: parent
            radius: width / 2
            continuous: false
            tint: root.on ? Glass.active : (press.containsMouse ? Glass.fillHover : Glass.fill)
            Behavior on tint { ColorAnimation { duration: Glass.fadeMs } }
        }
        GlassIcon {
            anchors.centerIn: parent
            name: root.icon
            size: Math.round(root.disc * 0.4)
            color: root.on ? root.tone : Glass.ink
        }
        FocusMark { shown: press.activeFocus; radius: width / 2 }
    }

    Row {
        visible: root.label !== ""
        anchors { horizontalCenter: parent.horizontalCenter; top: face.bottom; topMargin: 8 }
        GlassText { id: name; text: root.label; size: Glass.textSmall; width: Math.min(implicitWidth, root.width - (root.expandable ? 14 : 0)) }
        GlassIcon { visible: root.expandable; anchors.verticalCenter: parent.verticalCenter; name: "unfold_more"; size: 14; opacity: 0.85 }
    }

    PressArea {
        id: press
        anchors.fill: parent
        holds: root.expandable
        holdMs: Glass.holdMs
        cursorShape: Qt.PointingHandCursor
        onTapped: root.tapped()
        onHeld: root.held()
        Accessible.role: Accessible.CheckBox
        Accessible.name: root.label
        Accessible.checked: root.on
        Accessible.onPressAction: root.tapped()
    }
}
