import QtQuick
import qs.modules.common.glass

// A plate of the launcher's cards (calculator, clipboard, emoji, web): a faint pane on the phone's glass, white when it is
// the picked one. Anything declared inside lands on it.
GlassPane {
    id: root

    property color fill: Glass.fill
    property bool pressed: false

    readonly property real faceW: width
    readonly property real faceH: height

    radius: 28
    tint: root.fill
    scale: root.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Glass.pressMs; easing.type: Easing.OutCubic } }
    Behavior on tint { ColorAnimation { duration: Glass.pressMs } }
}
