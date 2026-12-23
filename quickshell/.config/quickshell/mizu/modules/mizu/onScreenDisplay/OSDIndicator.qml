import QtQuick
import qs.modules.common.glass

// Minimal Glass v3 OSD pill for volume, microphone and brightness changes.
// Pure UI: OSDPopup.qml feeds `kind`, `value` and `muted`.
Item {
    id: root

    property string kind: "volume"   // "volume" | "mic" | "brightness"
    property real value: 0           // 0-100 (volume can be pushed past 100)
    property bool muted: false

    readonly property alias blurRegion: pane.blurRegion

    readonly property string iconName: {
        if (kind === "brightness")
            return "brightness_6"
        if (kind === "mic")
            return muted ? "mic_off" : "mic"
        if (muted)
            return "volume_off"
        return value < 34 ? "volume_down" : "volume_up"
    }

    readonly property bool showsMuted: root.muted && root.kind !== "brightness"
    readonly property bool over: !root.showsMuted && root.value > 100.5
    readonly property real shown: Math.max(0, Math.min(100, root.value))

    readonly property color iconTint: {
        if (root.showsMuted)
            return Glass.warnInk
        if (root.over)
            return Glass.warnInk
        if (root.kind === "brightness")
            return Glass.sun
        return Glass.ink
    }

    readonly property color barFill: {
        if (root.showsMuted)
            return Glass.inkSoft
        if (root.over)
            return Glass.red
        if (root.kind === "brightness")
            return Glass.sun
        return Glass.active
    }

    width: 280
    height: 52

    GlassPane {
        id: pane
        anchors.fill: parent
        deep: true
        continuous: false
        radius: root.height / 2
    }

    GlassIcon {
        id: glyph
        x: 18
        anchors.verticalCenter: parent.verticalCenter
        size: 22
        name: root.iconName
        color: root.iconTint
    }

    Rectangle {
        id: track
        anchors {
            left: glyph.right
            leftMargin: 12
            right: readout.left
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        height: 6
        radius: 3
        color: Glass.track

        Rectangle {
            width: Math.round(parent.width * (root.shown / 100))
            height: parent.height
            radius: 3
            color: root.barFill
            opacity: root.showsMuted ? 0.45 : 1
            Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
    }

    GlassText {
        id: readout
        anchors {
            right: parent.right
            rightMargin: 18
            verticalCenter: parent.verticalCenter
        }
        width: 44
        horizontalAlignment: Text.AlignRight
        strong: true
        text: root.showsMuted ? Glass.t("Mute", "Tắt") : (Math.round(root.value) + "%")
        color: root.showsMuted || root.over ? Glass.warnInk : Glass.ink
    }
}
