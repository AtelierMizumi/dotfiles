import QtQuick
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus
import "NoticeLine.js" as N

// Time, date, and one place that is shared by the song, the weather while nothing plays, and a notification for a moment.
Item {
    id: root
    required property var bar
    readonly property var marks: ({ time: time, date: date, line: line })
    readonly property bool h24: SettingsService.flag("time.use24h")

    HeadButton {
        id: time
        name: Glass.t("Calendar", "Lịch")
        x: 6
        width: root.h24 ? 62 : 90
        lit: root.bar.openSide === "center"
        onTapped: root.bar.toggle("center")
        Slot {
            anchors.centerIn: parent
            widest: root.h24 ? "00:00" : "00:00 AM"
            text: Qt.formatTime(root.bar.clockDate, root.h24 ? "HH:mm" : "h:mm AP")
            align: Text.AlignHCenter
            strong: true
        }
    }
    HeadButton {
        id: date
        visible: root.bar.shows("date")
        name: Glass.t("Calendar", "Lịch")
        x: time.x + time.width
        width: visible ? 126 : 0
        onTapped: root.bar.toggle("center")
        Slot { anchors.centerIn: parent; widest: "Th 7, 28 thg 12"; text: OneLook.day(root.bar.clockDate); align: Text.AlignHCenter }
    }

    HeadButton {
        id: line
        readonly property var notice: root.bar.notice
        readonly property bool song: root.bar.shows("media") && (root.bar.mediaSource.present || BarProbe.fake.title !== undefined)
        x: date.x + date.width
        width: root.width - x - 6
        name: notice ? Glass.t("Notifications", "Thông báo") : (song ? Glass.t("Now playing", "Đang phát") : Glass.t("Weather", "Thời tiết"))
        onTapped: {
            if (!notice) return root.bar.toggle("center")
            root.bar.passNotice()
            root.bar.phone.openOn(root.bar.screen, "notes")
        }
        onWheeled: direction => { if (song && !notice) root.bar.mediaSource.changeVolume(direction) }

        // Each kind of content fades in the same place; the place itself stays.
        component Kind: Item {
            property bool current: false
            anchors.fill: parent
            opacity: current ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        }
        Kind {
            current: line.notice === null && line.song
            ClippingRectangle {
                x: 9
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22; radius: 8
                color: Glass.fill
                GlassIcon { anchors.centerIn: parent; name: "music_note"; size: 14; visible: cover.status !== Image.Ready }
                Image { id: cover; anchors.fill: parent; source: root.bar.mediaSource.artUrl; sourceSize { width: 44; height: 44 } fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Slot {
                anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: BarProbe.fake.title ?? root.bar.mediaSource.title
                soft: !root.bar.mediaSource.playing && BarProbe.fake.title === undefined
                fades: true
            }
        }
        Kind {
            current: line.notice === null && !line.song && root.bar.shows("weather")
            GlassIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: root.bar.weatherSource.iconName }
            Slot {
                anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: root.bar.weatherSource.temperatureText === "" ? "" : root.bar.weatherSource.temperatureText + "  " + root.bar.weatherText
                fades: true
            }
        }
        Kind {
            current: line.notice !== null
            GlassIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: N.stays(line.notice) ? "priority_high" : "notifications"; color: N.stays(line.notice) ? Glass.warnInk : Glass.ink }
            Slot {
                property string last: ""
                anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: !line.notice ? last : (line.notice.more ? Glass.t(line.notice.more + " more notifications", "Còn " + line.notice.more + " thông báo nữa") : N.line(line.notice))
                onTextChanged: last = text
                fades: true
            }
        }
    }
}
