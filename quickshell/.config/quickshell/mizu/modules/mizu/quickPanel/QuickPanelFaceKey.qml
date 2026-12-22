import QtQuick
import qs.modules.common.widgets

// Hover pill button rendered over QuickPanel banner and avatar images ("Change", "Frame").
Item {
    id: fk

    required property var mt

    property string icon: ""
    property string text: ""
    property real size: 50
    readonly property bool hovered: fkArea.containsMouse

    signal clicked()

    implicitWidth: (fk.text === "" ? fk.size : fkRow.implicitWidth + 34) + 4
    implicitHeight: fk.size + 4

    // A little see-through at rest, like the remove badge; solid under the pointer.
    opacity: fk.hovered ? 1 : 0.8
    Behavior on opacity {
        NumberAnimation {
            duration: 120
        }
    }

    Rectangle {
        x: 4
        y: 4
        width: fk.width - 4
        height: fk.height - 4
        radius: height / 2
        color: fk.mt.pLineShadow
    }

    Rectangle {
        width: fk.width - 4
        height: fk.height - 4
        x: fkArea.pressed ? 4 : 0
        y: fkArea.pressed ? 4 : 0
        radius: height / 2
        color: fkArea.containsMouse ? fk.mt.pSurfaceHover : fk.mt.pSurface
        border.width: 3
        border.color: fkArea.containsMouse ? fk.mt.colBorder : fk.mt.pLine

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: height / 2
            color: "transparent"
            border.width: 3
            border.color: fk.mt.pRingWhite
        }

        Row {
            id: fkRow
            anchors.centerIn: parent
            spacing: 8

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: fk.icon
                size: fk.text === "" ? 20 : 22
                color: fk.mt.pInk
            }

            Text {
                visible: fk.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: fk.text
                color: fk.mt.pInk
                font.family: fk.mt.fontFamily
                font.pixelSize: 19
                font.weight: Font.ExtraBold
                font.styleName: fk.mt.fontStyleBold
            }
        }
    }

    MouseArea {
        id: fkArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: fk.clicked()
    }
}
