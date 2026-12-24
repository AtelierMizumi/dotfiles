import QtQuick
import Quickshell.Widgets
import qs.modules.common.glass

// Volume, microphone and brightness while a key changes them: one standing bar, as on the phone. The box never changes;
// only the white part moves. Pure UI: OSDPopup.qml feeds `kind`, `value` and `muted`.
Item {
    id: root

    property string kind: "volume"   // "volume" | "mic" | "brightness"
    property real value: 0           // 0-100 (volume can be pushed past 100)
    property bool muted: false

    readonly property alias glass: pane
    readonly property bool silent: root.muted && root.kind !== "brightness"
    readonly property bool over: !root.silent && root.value > 100.5
    readonly property real level: Math.max(0, Math.min(1, root.value / 100))
    readonly property string iconName: root.kind === "brightness" ? "brightness_6"
        : root.kind === "mic" ? (root.silent ? "mic_off" : "mic")
        : root.silent ? "volume_off" : (root.value < 34 ? "volume_down" : "volume_up")

    width: 72
    height: 224

    GlassPane { id: pane; anchors.fill: parent; deep: true; continuous: false; radius: width / 2 }

    ClippingRectangle {
        anchors { fill: parent; margins: 6 }
        radius: width / 2
        color: Glass.fill
        Rectangle {
            id: part
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.round(parent.height * root.level)
            color: root.over ? Glass.warnInk : Glass.active
            opacity: root.silent ? 0.35 : 1
        }
    }

    // On the white part the ink is dark, above it white.
    function covers(y) { return !root.silent && part.height > root.height - 6 - y }
    GlassText {
        y: 18
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        strong: true
        digits: true
        text: root.silent ? Glass.t("Off", "Tắt") : Math.round(root.value)
        color: root.covers(28) ? Glass.activeInk : Glass.ink
    }
    GlassIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 22
        size: 28
        name: root.iconName
        color: !root.covers(y + height / 2) ? Glass.ink : (root.kind === "brightness" ? Glass.amber : Glass.blue)
    }
}
