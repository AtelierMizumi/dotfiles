import QtQuick

// The content of one panel beside the phone, 316 wide (SidePanel.qml draws the title, the keys and the glass). Its height is
// settled when it opens and only follows what the user does in it: lists of changing length go into a SideList.
Item {
    id: root

    required property var phone
    required property var side
    property var how: ({})                 // what the caller asked for besides opening it
    readonly property var source: phone.source
    property string title: ""
    property var keys: []                  // [{ icon, name, run, on }] beside the close key
    default property alias content: column.data

    width: 316
    implicitHeight: column.implicitHeight

    Column { id: column; width: 316 }
}
