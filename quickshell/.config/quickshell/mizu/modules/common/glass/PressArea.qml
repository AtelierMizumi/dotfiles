import QtQuick

// What a control understands: a tap, or a hold / right click that opens more. One press is only ever one of the two, and
// a press that leaves the control is neither. Space or Enter taps, Shift with it opens.
MouseArea {
    id: root

    property bool holds: true            // there is something to open
    property int holdMs: 380
    property bool opened: false
    readonly property bool down: pressed && containsMouse && pressedButtons & Qt.LeftButton
    signal tapped()
    signal held()

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    hoverEnabled: true
    activeFocusOnTab: true

    Timer {
        id: hold
        interval: root.holdMs
        onTriggered: { root.opened = true; root.held() }
    }

    onPressed: mouse => {
        root.opened = false
        if (root.holds && mouse.button === Qt.LeftButton)
            hold.restart()
    }
    onContainsMouseChanged: if (!containsMouse) hold.stop()
    onCanceled: hold.stop()
    onReleased: mouse => {
        hold.stop()
        if (root.opened || !root.containsMouse)
            return
        if (mouse.button === Qt.LeftButton)
            root.tapped()
        else if (root.holds)
            root.held()
    }

    Keys.onPressed: event => {
        if (event.isAutoRepeat || ![Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key))
            return
        event.accepted = true
        if (!(event.modifiers & Qt.ShiftModifier))
            root.tapped()
        else if (root.holds)
            root.held()
    }
}
