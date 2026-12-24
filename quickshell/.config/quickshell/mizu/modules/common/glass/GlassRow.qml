import QtQuick

// One line of a panel. `kind`: "choice" (one of several, white when chosen), "switch", "action" or "info" (nothing to press).
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string detail: ""
    property string kind: "action"
    property bool on: false
    property bool danger: false
    property bool expandable: false
    property bool picked: false                         // a page of a list: white like a choice, but without the tick
    readonly property bool chosen: kind === "choice" && on || picked
    readonly property bool narrow: width < 160         // several beside each other: only the title, in the middle
    signal tapped()
    signal held()

    implicitWidth: 316
    implicitHeight: 52
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: Glass.radiusRow
        color: root.chosen ? Glass.active : (press.containsMouse ? (root.narrow ? Glass.fillHover : Glass.fill) : (root.narrow ? Glass.fill : "transparent"))
        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
    }
    GlassIcon {
        id: glyph
        visible: root.icon !== ""
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 22
        color: root.chosen ? Glass.activeInk : (root.danger ? Glass.warnInk : Glass.ink)
    }
    Column {
        anchors { left: parent.left; leftMargin: root.icon !== "" ? 48 : (root.narrow ? 6 : 13); right: parent.right; rightMargin: root.narrow ? 6 : root.kind === "action" || root.kind === "info" ? 13 : 66; verticalCenter: parent.verticalCenter }
        GlassText { width: parent.width; text: root.title; strong: true; horizontalAlignment: root.narrow ? Text.AlignHCenter : Text.AlignLeft; color: root.chosen ? Glass.activeInk : (root.danger ? Glass.warnInk : Glass.ink) }
        GlassText { visible: root.detail !== ""; width: parent.width; text: root.detail; size: Glass.textSmall; color: root.chosen ? Glass.activeSoft : Glass.inkSoft }
    }
    GlassIcon { visible: root.chosen && !root.narrow && !root.picked; anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
        name: "check"; color: Glass.blue }
    Rectangle {
        visible: root.kind === "switch"
        anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
        width: 48
        height: 28
        radius: 14
        color: root.on ? Glass.switchOn : Glass.track
        Behavior on color { ColorAnimation { duration: Glass.fadeMs } }
        Rectangle {
            x: root.on ? 23 : 3
            y: 3
            width: 22
            height: 22
            radius: 11
            color: Glass.active
            Behavior on x { NumberAnimation { duration: Glass.fadeMs; easing.type: Easing.OutBack; easing.overshoot: Glass.bounce } }
        }
    }
    FocusMark { shown: press.activeFocus }

    PressArea {
        id: press
        anchors.fill: parent
        enabled: root.kind !== "info"
        holds: root.expandable
        holdMs: Glass.holdMs
        cursorShape: Qt.PointingHandCursor
        onTapped: root.tapped()
        onHeld: root.held()
        Accessible.role: root.kind === "switch" ? Accessible.CheckBox : (root.kind === "choice" ? Accessible.RadioButton : Accessible.Button)
        Accessible.name: root.title
        Accessible.checked: root.on
        Accessible.onPressAction: root.tapped()
    }
}
