import QtQuick

// How a control answers a press: down at once, back with a spring.
//   scale: press.down ? Glass.pressed : 1
//   Behavior on scale { Bounce { down: press.down } }
NumberAnimation {
    property bool down: false
    duration: down ? Glass.pressMs : Glass.bounceMs
    easing.type: down ? Easing.OutCubic : Easing.OutBack
    easing.overshoot: Glass.bounce
}
