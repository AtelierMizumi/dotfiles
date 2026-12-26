import QtQuick
import Quickshell

// One line to type in.
Rectangle {
    id: root
    property string placeholder: ""
    property alias text: input.text
    property alias input: input
    property bool wrong: false                 // what is in it cannot be used
    signal accepted()
    signal cancelled()

    width: 316
    height: 42
    radius: 14
    color: input.activeFocus ? Glass.fillHover : Glass.fill
    Behavior on color { ColorAnimation { duration: Glass.pressMs } }

    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter
        color: root.wrong ? Glass.warnInk : Glass.ink
        selectionColor: Glass.blue
        selectedTextColor: Glass.ink
        font { family: Glass.font; pixelSize: Glass.textSize; weight: Font.Medium }
        renderType: (QsWindow.window && QsWindow.window.scaledText === true) ? Text.QtRendering : Text.NativeRendering
        activeFocusOnTab: true
        clip: true
        onAccepted: root.accepted()
        Keys.onEscapePressed: root.cancelled()
        Accessible.name: root.placeholder
    }
    GlassText {
        anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        visible: input.text === ""
        text: root.placeholder
        soft: true
    }
    FocusMark { shown: input.activeFocus; radius: parent.radius + 2 }
}
