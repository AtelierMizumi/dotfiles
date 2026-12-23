import QtQuick
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass

// What is playing: picture, title, who, three keys and how far it is. `awake` is false while nobody can see it.
Item {
    id: root

    property bool awake: false
    property real played: 0                // 0..1

    width: 376
    height: 136

    MediaSource { id: media }

    function look() {
        const p = media.player
        played = p && p.positionSupported && p.lengthSupported && p.length > 0 ? Math.max(0, Math.min(1, p.position / p.length)) : 0
    }
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.awake && media.playing; onTriggered: root.look() }
    onAwakeChanged: if (awake) look()
    Connections { target: media; function onTitleChanged() { root.look() } }

    GlassPane { anchors.fill: parent; radius: 40; tint: Glass.fill }

    ClippingRectangle {
        x: 18
        y: 16
        width: 62
        height: 62
        radius: 19
        color: Glass.fill
        GlassIcon { anchors.centerIn: parent; visible: art.status !== Image.Ready; name: "music_note"; size: 28; color: Glass.inkSoft }
        Image {
            id: art
            anchors.fill: parent
            source: media.artUrl
            sourceSize { width: 124; height: 124 }
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Slot { x: 94; y: 25; width: 98; text: media.present ? media.title : OneLook.t("Nothing playing", "Chưa phát gì"); strong: true; fades: true }
    Slot { x: 94; y: 48; width: 98; text: media.present ? media.artist : ""; size: Glass.textSmall; soft: true; fades: true }

    Row {
        x: 204
        y: 26
        spacing: 14
        enabled: media.present            // the keys dim themselves
        OneKey { bare: true; width: 42; height: 42; size: 28; icon: "skip_previous"; name: OneLook.t("Previous", "Bài trước"); onTapped: media.previous() }
        OneKey { bare: true; width: 42; height: 42; size: 28; icon: media.playing ? "pause" : "play_arrow"; name: OneLook.t("Play or pause", "Phát hoặc dừng"); onTapped: media.togglePlaying() }
        OneKey { bare: true; width: 42; height: 42; size: 28; icon: "skip_next"; name: OneLook.t("Next", "Bài sau"); onTapped: media.next() }
    }

    Rectangle {
        x: 18
        y: 100
        width: 340
        height: 5
        radius: 2.5
        color: Glass.track
        Rectangle { width: Math.round(parent.width * root.played); height: 5; radius: 2.5; color: Glass.active; visible: width >= 5 }
    }
}
