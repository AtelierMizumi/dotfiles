import QtQuick
import Quickshell.Widgets
import qs.modules.common.glass
import "../../mediaControls/MediaMath.js" as Media

// A record with the cover as its label. It turns once when the song changes, and is still otherwise.
Item {
    id: root
    required property var media
    property bool live: true
    readonly property var player: root.media.player
    readonly property bool measured: root.player !== null && root.player.lengthSupported && root.player.positionSupported && root.player.length > 0
    property real played: 0

    function look() { root.played = root.measured ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0 }
    // The bar grows by a pixel every second or so: looking every five is enough.
    Timer { interval: 5000; repeat: true; triggeredOnStart: true; running: root.live && root.media.playing; onTriggered: root.look() }
    Connections {
        target: root.media
        function onTitleChanged() {
            root.look()
            if (root.media.present && !Glass.reduced)
                turn.restart()
        }
    }

    Item {
        id: disc
        x: 22; y: 22
        width: 132; height: 132
        NumberAnimation { id: turn; target: disc; property: "rotation"; from: 0; to: 360; duration: 900; easing.type: Easing.OutCubic }
        // Grooves: a few rings, each a little lighter or darker than the last.
        Repeater {
            model: 6
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: 132 - index * 9; height: width; radius: width / 2
                color: index % 2 === 0 ? Glass.vinyl : Glass.groove
            }
        }
        ClippingRectangle {
            anchors.centerIn: parent
            width: 78; height: 78; radius: 39
            color: Glass.blue
            GlassIcon { anchors.centerIn: parent; visible: art.status !== Image.Ready; name: "music_note"; size: 28 }
            Image { id: art; anchors.fill: parent; source: root.media.artUrl; sourceSize { width: 160; height: 160 } fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Glass.vinyl }
    }

    GlassText { x: 174; y: 47; width: root.width - 198; text: root.media.present ? root.media.title : Glass.t("Nothing playing", "Chưa phát gì"); size: Glass.textTitle; strong: true }
    GlassText { x: 174; y: 75; width: root.width - 198; text: root.media.artist; size: Glass.textSmall; soft: true }
    Rectangle {
        x: 174; y: 108
        visible: root.media.present
        width: root.width - 198; height: 5; radius: 2.5
        color: Glass.track
        Rectangle { visible: root.played > 0; width: Math.max(5, Math.round(parent.width * root.played)); height: 5; radius: 2.5; color: Glass.active }
    }
    GlassText {
        x: 174; y: 121
        visible: root.media.present
        text: !root.media.playing ? Glass.t("Paused", "Đang dừng") : (root.measured ? Media.fmt(root.player.length) : "")
        size: Glass.textSmall; soft: true; digits: true
    }
}
