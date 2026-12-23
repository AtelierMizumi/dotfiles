import QtQuick
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus
import "../CalendarMath.js" as C
import "../../mediaControls/MediaMath.js" as Media

// A month, the chosen day, the weather and the player. Six weeks and two events always have their place, and whether there
// is a player is settled when the panel opens: nothing in it moves by itself.
Item {
    id: root
    required property var bar
    readonly property bool vi: SettingsService.get("system.language") !== "en"
    readonly property var today: root.bar.clockDate
    property int shift: 0
    property string chosen: ""
    property bool withPlayer: false
    readonly property var view: C.monthStart(root.today, root.shift)
    readonly property var cells: C.monthGrid(root.view, root.today, 1)
    readonly property var chosenCell: root.cells.find(c => root.chosen === "" ? c.isToday : c.key === root.chosen) ?? null
    readonly property string chosenKey: root.chosenCell ? root.chosenCell.key : root.chosen
    readonly property var events: (CalendarCardService.byDay[root.chosenKey] ?? [])
    // Max 4 visible entries; grows/shrinks smoothly when picking another day or after sync.
    readonly property int visibleRows: Math.min(4, Math.max(1, root.events.length))
    readonly property int eventsHeight: root.visibleRows * 26
    readonly property int weatherY: 322 + root.eventsHeight + 14
    readonly property int playerY: root.weatherY + 48
    implicitHeight: root.withPlayer ? (root.playerY + 112 + 18) : (root.weatherY + 48)
    function prepare() {
        root.withPlayer = root.bar.mediaSource.present && root.bar.shows("media")
        root.shift = 0
        root.chosen = ""
    }

    // ===== month =====
    GlassText {
        x: 24; y: 14
        text: root.vi ? "Tháng " + (root.view.getMonth() + 1) + ", " + root.view.getFullYear() : C.monthTitle(root.view)
        size: Glass.textTitle
        strong: true
    }
    Row {
        anchors { right: parent.right; rightMargin: 18 }
        y: 10
        spacing: 4
        HeadButton { width: 32; anchors.verticalCenter: undefined; name: Glass.t("Previous month", "Tháng trước"); onTapped: root.shift--; GlassIcon { anchors.centerIn: parent; name: "chevron_left" } }
        HeadButton { width: 32; anchors.verticalCenter: undefined; name: Glass.t("This month", "Tháng này"); enabled: root.shift !== 0; opacity: enabled ? 1 : 0.35; onTapped: { root.shift = 0; root.chosen = "" } GlassIcon { anchors.centerIn: parent; name: "today" } }
        HeadButton { width: 32; anchors.verticalCenter: undefined; name: Glass.t("Next month", "Tháng sau"); onTapped: root.shift++; GlassIcon { anchors.centerIn: parent; name: "chevron_right" } }
    }
    readonly property real cell: (width - 36) / 7
    Repeater {
        model: root.vi ? ["T2", "T3", "T4", "T5", "T6", "T7", "CN"] : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        GlassText { required property int index; required property string modelData; x: 18 + index * root.cell; y: 52; width: root.cell; horizontalAlignment: Text.AlignHCenter; text: modelData; size: Glass.textSmall; soft: true }
    }
    MouseArea { x: 18; y: 74; width: parent.width - 36; height: 240; onWheel: wheel => root.shift += wheel.angleDelta.y > 0 ? -1 : 1 }
    Repeater {
        model: 42
        Item {
            id: day
            required property int index
            readonly property var it: root.cells[index]
            readonly property bool picked: it.key === root.chosenKey
            readonly property int marks: Math.min(3, (CalendarCardService.byDay[it.key] ?? []).length)
            x: 18 + (index % 7) * root.cell + (root.cell - 38) / 2
            y: 74 + Math.floor(index / 7) * 40
            width: 38
            height: 38
            Rectangle { anchors.fill: parent; radius: 19; color: day.it.isToday ? Glass.active : (day.picked ? Glass.fillHover : (area.containsMouse ? Glass.fill : "transparent")) }
            GlassText {
                anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: day.marks > 0 ? -3 : 0 }
                text: day.it.day
                digits: true
                strong: day.it.isToday
                color: day.it.isToday ? Glass.blue : Glass.ink
                opacity: day.it.inMonth ? 1 : 0.42
            }
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 5 }
                spacing: 3
                Repeater { model: day.marks; Rectangle { width: 4; height: 4; radius: 2; color: day.it.isToday ? Glass.blue : Glass.ink } }
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.chosen = day.it.key; Accessible.role: Accessible.Button; Accessible.name: day.it.key }
        }
    }

    // ===== the chosen day =====
    Column {
        x: 24; y: 322
        width: parent.width - 48
        GlassText {
            visible: root.events.length === 0
            height: 26
            width: parent.width
            verticalAlignment: Text.AlignVCenter
            soft: true
            text: Glass.t("Nothing planned", "Không có sự kiện nào")
        }
        Repeater {
            model: root.events.slice(0, 4)
            Row {
                id: event
                required property var modelData
                required property int index
                height: 26
                spacing: 12
                Slot { widest: "Cả ngày"; text: event.modelData.time || Glass.t("All day", "Cả ngày"); soft: true }
                Slot { width: root.width - 48 - 74; text: event.modelData.title + (event.index === 3 && root.events.length > 4 ? "  +" + (root.events.length - 4) : ""); strong: true }
            }
        }
    }
    Row {
        x: 24; y: root.weatherY
        spacing: 12
        GlassIcon { anchors.verticalCenter: parent.verticalCenter; name: root.bar.weatherSource.iconName; size: 26 }
        GlassText { anchors.verticalCenter: parent.verticalCenter; text: root.bar.weatherSource.temperatureText || "--"; size: Glass.textTitle; strong: true }
        Slot { anchors.verticalCenter: parent.verticalCenter; width: root.width - 150; soft: true; text: [root.bar.weatherText, root.bar.weatherSource.areaText].filter(Boolean).join(", ") }
    }

    // ===== player =====
    Item {
        id: player
        visible: root.withPlayer
        x: 18; y: root.playerY
        width: parent.width - 36
        height: 112
        readonly property var media: root.bar.mediaSource
        readonly property var p: media.player
        readonly property real length: p && p.lengthSupported ? p.length : 0
        readonly property bool seekable: p !== null && length > 0 && p.canSeek && p.positionSupported
        property real wanted: -1

        // The player does not announce its position: ask once a second, only while this can be seen.
        Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.visible && root.withPlayer && player.media.playing; onTriggered: if (player.p) player.p.positionChanged() }

        GlassPane { anchors.fill: parent; radius: 30; tint: Glass.fill }
        MediaAura {
            anchors.fill: parent
            radius: 30
            artUrl: player.media.artUrl
            playing: player.media.playing
        }
        ClippingRectangle {
            x: 14; y: 14
            width: 52; height: 52; radius: 16
            color: Glass.fill
            GlassIcon { anchors.centerIn: parent; name: "music_note"; size: 24; visible: art.status !== Image.Ready }
            Image { id: art; anchors.fill: parent; source: player.media.artUrl; sourceSize { width: 104; height: 104 } fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        Slot { x: 80; y: 18; width: parent.width - 80 - 126; text: BarProbe.fake.title ?? player.media.title; strong: true; fades: true }
        Slot { x: 80; y: 42; width: parent.width - 80 - 126; text: player.media.artist; size: Glass.textSmall; soft: true; fades: true }
        Row {
            anchors { right: parent.right; rightMargin: 10 }
            y: 20
            component Key: HeadButton { property string icon: ""; width: 36; height: 40; anchors.verticalCenter: undefined; GlassIcon { anchors.centerIn: parent; name: parent.parent.icon; size: 26 } }
            Key { name: Glass.t("Previous", "Bài trước"); icon: "skip_previous"; onTapped: player.media.previous() }
            Key { name: Glass.t("Play or pause", "Phát hoặc dừng"); icon: player.media.playing ? "pause" : "play_arrow"; onTapped: player.media.togglePlaying() }
            Key { name: Glass.t("Next", "Bài sau"); icon: "skip_next"; onTapped: player.media.next() }
        }
        Slot { x: 16; y: 82; widest: "0:00:00"; text: Media.fmt(player.wanted >= 0 ? player.wanted * player.length : (player.p?.position ?? 0)); size: Glass.textSmall; soft: true }
        Slot { anchors { right: parent.right; rightMargin: 16 } y: 82; widest: "0:00:00"; align: Text.AlignRight; text: Media.fmt(player.length); size: Glass.textSmall; soft: true }
        Item {
            id: lane
            x: 78; y: 80
            width: parent.width - 156
            height: 20
            readonly property real frac: player.wanted >= 0 ? player.wanted : Media.ratio(player.p?.position ?? 0, player.length)
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5; color: Glass.track }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * lane.frac); height: 5; radius: 2.5; color: Glass.active }
            Rectangle { visible: hit.containsMouse && player.seekable; x: Math.round(parent.width * lane.frac) - 7; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: Glass.active }
            MouseArea {
                id: hit
                anchors.fill: parent
                enabled: player.seekable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function at(mouse) { return Math.max(0, Math.min(1, mouse.x / width)) }
                onPressed: mouse => player.wanted = at(mouse)
                onPositionChanged: mouse => { if (pressed) player.wanted = at(mouse) }
                // Sent once, when it is let go: a drag must not stutter the music.
                onReleased: { player.p.position = player.wanted * player.length; player.p.positionChanged(); player.wanted = -1 }
                onCanceled: player.wanted = -1
            }
        }
    }
}
