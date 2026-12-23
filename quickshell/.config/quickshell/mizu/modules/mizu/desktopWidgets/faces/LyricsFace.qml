import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.bar.glass

// Three lines of the song, straight on the wallpaper: the one before, the one that is sung, the one to come. A new line
// moves all of them up by one place; nothing else moves.
Item {
    id: root
    required property var clock
    property bool tools: false                  // the right click's row
    readonly property int pitch: 60

    Cloud { x: 30; y: 34; width: root.width - 120; height: 150 }

    Item {
        width: root.width
        height: 3 * root.pitch
        Repeater {
            model: root.clock.lines.length
            Loader {
                id: slot
                required property int index
                readonly property int away: index - root.clock.index
                active: Math.abs(away) <= 2
                width: root.width; height: root.pitch
                y: (away + 1) * root.pitch
                opacity: away === 0 ? 1 : (away === 1 ? 0.55 : (away === -1 ? 0.35 : 0))
                visible: opacity > 0
                Behavior on y { enabled: !Glass.reduced; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                sourceComponent: LyricRow { clock: root.clock; place: slot.index }
            }
        }
        GlassIcon {
            y: root.pitch + 12
            name: "music_note"; size: 36
            opacity: root.clock.gap && root.clock.present ? 0.7 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
        }
    }

    Slot {
        y: 196
        width: root.width - 330
        opacity: root.tools ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        fades: true
        text: [root.clock.title, root.clock.artist].filter(t => t !== "").join(", ")
            + (root.clock.lines.length > 0 ? "" : (LyricsService.status === "loading" ? Glass.t("  (looking for the words)", "  (đang tìm lời)")
            : (LyricsService.status === "offline" ? Glass.t("  (no network for the words)", "  (không có mạng để tìm lời)") : "")))
    }

    // Too early or too late: this song's own shift, remembered.
    GlassPane {
        y: 190
        width: 344; height: 40; radius: 20
        deep: true
        visible: opacity > 0
        opacity: root.tools ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        HoverHandler { id: on }
        Timer { running: root.tools && !on.hovered; interval: 4000; onTriggered: root.tools = false }
        Row {
            x: 4
            height: parent.height
            HeadButton { width: 84; height: 32; name: Glass.t("Earlier", "Sớm hơn"); onTapped: LyricsService.nudge(250); GlassText { anchors.centerIn: parent; text: Glass.t("Earlier", "Sớm hơn") } }
            HeadButton { width: 70; height: 32; name: Glass.t("No shift", "Bỏ chỉnh"); onTapped: LyricsService.setTrackOffset(0)
                Slot { anchors.centerIn: parent; widest: "-10,00 s"; align: Text.AlignHCenter; soft: true; text: (LyricsService.trackOffsetMs > 0 ? "+" : "") + (LyricsService.trackOffsetMs / 1000).toFixed(2) + " s" } }
            HeadButton { width: 90; height: 32; name: Glass.t("Later", "Muộn hơn"); onTapped: LyricsService.nudge(-250); GlassText { anchors.centerIn: parent; text: Glass.t("Later", "Muộn hơn") } }
            HeadButton { width: 46; height: 32; name: Glass.t("Look again", "Tìm lại"); onTapped: LyricsService.refresh(); GlassIcon { anchors.centerIn: parent; name: "refresh" } }
            HeadButton { width: 46; height: 32; name: Glass.t("Hide the lyrics", "Ẩn lời hát"); onTapped: LyricsService.setShown(false); GlassIcon { anchors.centerIn: parent; name: "visibility_off" } }
        }
    }
}
