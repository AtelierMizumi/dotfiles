import QtQuick
import qs.modules.common.glass

// One line of the Today card: a task with its box, or an entry of the calendar with its colour. A click on a task's title
// edits it: Enter keeps the text, Esc does not. `tools` is the room at its end, always kept, for what a pointer brings up.
Item {
    id: root
    property string title: ""
    property string time: ""
    property bool done: false
    property bool ticks: true                  // it can be ticked off
    property bool edits: true
    property color mark: "transparent"         // an entry's colour, when there is nothing to tick
    property real tools: 0
    readonly property bool hovered: point.hovered
    readonly property bool editing: input.visible
    signal ticked()
    signal renamed(string title)

    height: 44
    function edit() {
        if (!root.edits)
            return
        input.text = root.title
        input.visible = true
        input.forceActiveFocus()
        input.selectAll()
    }
    function finish(keep) {
        if (!input.visible)
            return
        const text = input.text.trim()
        input.visible = false
        input.focus = false
        if (keep && text !== "" && text !== root.title)
            root.renamed(text)
    }

    HoverHandler { id: point }
    Rectangle {
        anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
        radius: Glass.radiusRow
        color: point.hovered || root.editing ? Glass.fill : "transparent"
        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
    }
    Rectangle {
        x: root.ticks ? 12 : 19
        anchors.verticalCenter: parent.verticalCenter
        width: root.ticks ? 24 : 10; height: width; radius: width / 2
        color: root.ticks ? (root.done ? Glass.active : (box.containsMouse ? Qt.alpha(Glass.ink, 0.4) : Glass.fillHover)) : root.mark
        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
        GlassIcon { anchors.centerIn: parent; name: "check"; color: Glass.blue; opacity: root.ticks && root.done ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Glass.pressMs } } }
        FocusMark { shown: box.activeFocus; radius: 16 }
        PressArea {
            id: box
            anchors { fill: parent; margins: -8 }
            enabled: root.ticks
            holds: false
            cursorShape: Qt.PointingHandCursor
            onTapped: root.ticked()
            Accessible.role: Accessible.CheckBox
            Accessible.name: root.title
            Accessible.checked: root.done
        }
    }
    GlassText {
        id: label
        x: 48
        width: root.width - 48 - 12 - root.tools - (root.time !== "" ? 52 : 0)
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        visible: !root.editing
        text: root.title
        font.strikeout: root.done
        opacity: root.done ? 0.66 : 1
        PressArea {
            anchors.fill: parent
            enabled: root.edits
            holds: false
            activeFocusOnTab: root.edits
            cursorShape: root.edits ? Qt.IBeamCursor : Qt.ArrowCursor
            onTapped: root.edit()
            Accessible.role: Accessible.Button
            Accessible.name: Glass.t("Edit ", "Sửa ") + root.title
            FocusMark { shown: parent.activeFocus; radius: 14; anchors.margins: 4 }
        }
    }
    GlassText {
        visible: root.time !== ""
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: root.time
        digits: true
        soft: true
    }
    TextInput {
        id: input
        x: 48; width: label.width; height: parent.height
        visible: false
        verticalAlignment: TextInput.AlignVCenter
        color: Glass.ink
        selectionColor: Glass.blue
        selectedTextColor: Glass.ink
        font { family: Glass.font; pixelSize: Glass.textSize; weight: Font.Medium }
        renderType: Text.NativeRendering
        clip: true
        maximumLength: 200
        onAccepted: root.finish(true)
        onActiveFocusChanged: if (!activeFocus) root.finish(true)
        Keys.onEscapePressed: root.finish(false)
        Accessible.name: root.title
    }
}
