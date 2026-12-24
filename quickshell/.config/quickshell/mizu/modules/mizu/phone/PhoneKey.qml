import QtQuick
import qs.modules.common.glass

// One key of the launcher's cards. It answers on the press, like a real calculator, and with `autoRepeat` keeps going
// while it is held (backspace). `lit` is the one key that finishes the job: white, with dark ink.
Item {
    id: key

    property string label: ""
    property string icon: ""
    property string name: label            // what a screen reader says
    property color fill: Glass.fill
    property bool lit: false
    property color ink: key.lit ? Glass.activeInk : Glass.ink
    property real fontSize: 28
    property real iconSize: 30
    property bool autoRepeat: false
    readonly property bool hovered: area.containsMouse

    signal clicked()

    implicitWidth: 120
    implicitHeight: 64
    opacity: enabled ? 1 : 0.4

    PhonePlate {
        anchors.fill: parent
        scale: area.pressed ? Glass.pressed : 1
        Behavior on scale { Bounce { down: area.pressed } }
        radius: height / 2
        fill: key.lit ? Glass.active : (key.hovered && key.enabled ? Glass.fillHover : key.fill)
        pressed: area.pressed

        GlassText {
            anchors.centerIn: parent
            visible: key.icon === ""
            text: key.label
            color: key.ink
            size: key.fontSize
            strong: true
        }
        GlassIcon {
            anchors.centerIn: parent
            visible: key.icon !== ""
            name: key.icon
            size: key.iconSize
            color: key.ink
        }
    }

    Timer {
        id: repeater
        interval: 400
        repeat: true
        onTriggered: {
            interval = 60
            key.clicked()
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: {
            key.clicked()
            if (key.autoRepeat) {
                repeater.interval = 400
                repeater.restart()
            }
        }
        onReleased: repeater.stop()
        onCanceled: repeater.stop()
        Accessible.role: Accessible.Button
        Accessible.name: key.name
        Accessible.onPressAction: key.clicked()
    }
}
