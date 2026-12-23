import QtQuick

// Where the keyboard is. The one ring that is not glass: it must be seen on anything.
Rectangle {
    property bool shown: false
    anchors.fill: parent
    anchors.margins: -4
    visible: shown
    color: "transparent"
    radius: Glass.radiusRow
    border { width: 2; color: Glass.active }
}
