import QtQuick
import Quickshell
import qs.modules.common

// ColorOS 17 elevated frosted surface for desktop widgets:
// clean rounded corners, subtle 1px inner rim border, zero hard offset shadows or heavy cartoon outlines.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    property real cornerRadius: 26

    // Soft outer shadow band (cheap single rounded rect, no blur shader cost at idle).
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3
        radius: root.cornerRadius
        color: mt.dark ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0.06, 0.08, 0.14, 0.08)
        antialiasing: true
    }

    // Main frosted card surface.
    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: 3
        radius: root.cornerRadius
        color: mt.dark ? Qt.rgba(0.09, 0.10, 0.13, 0.90) : Qt.rgba(1, 1, 1, 0.92)
        border.width: 1
        border.color: mt.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0.07, 0.08, 0.12, 0.08)
        antialiasing: true

        // Subtle top rim highlight matching ColorOS 17 glass depth.
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: root.cornerRadius * 0.65
                rightMargin: root.cornerRadius * 0.65
            }
            height: 1
            color: mt.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.75)
        }
    }
}
