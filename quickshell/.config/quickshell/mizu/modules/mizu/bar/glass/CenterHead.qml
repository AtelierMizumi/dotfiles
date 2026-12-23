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
    readonly property bool hasSong: root.bar.shows("media") && (root.bar.mediaSource.present || BarProbe.fake.title !== undefined)
    readonly property string weatherLine: root.bar.weatherSource.temperatureText === "" ? "" : root.bar.weatherSource.temperatureText + "  " + root.bar.weatherText
    readonly property string noticeLine: !root.bar.notice ? "" : (root.bar.notice.more ? Glass.t(root.bar.notice.more + " more notifications", "Còn " + root.bar.notice.more + " thông báo nữa") : N.line(root.bar.notice))
    // What the island is measured for: the notification while one is up, otherwise the song/weather.
    readonly property string restText: hasSong ? (BarProbe.fake.title ?? root.bar.mediaSource.title) : (root.bar.shows("weather") ? weatherLine : "")
    readonly property real restWidth: restText === "" ? 0 : Math.max(restMetrics.advanceWidth, restMetrics.boundingRect.width)
    readonly property real noticeWidth: root.bar.notice === null ? 0 : Math.max(noticeMetrics.advanceWidth, noticeMetrics.boundingRect.width)
    readonly property real activeTextWidth: root.bar.notice !== null ? noticeWidth : restWidth
    // line sits at date.x + date.width, with rightMargin 6 and Slot margins 40 + 10 => 56px total chrome.
    readonly property int wantedNow: Math.ceil(date.x + date.width + (activeTextWidth > 0 ? 40 + activeTextWidth + 20 : 6))
    property int wantedWidth: 0
    // Resize immediately for notifications; debounce briefly when players swap tracks.
    onWantedNowChanged: {
        if (root.bar.notice !== null) {
            calm.stop()
            root.wantedWidth = root.wantedNow
        } else {
            calm.restart()
        }
    }
    Component.onCompleted: wantedWidth = wantedNow
    Timer { id: calm; interval: 180; onTriggered: root.wantedWidth = root.wantedNow }
    TextMetrics { id: restMetrics; font: probeText.font; text: root.restText }
    TextMetrics { id: noticeMetrics; font: probeText.font; text: root.noticeLine }
    GlassText { id: probeText; visible: false; digits: true }

    HeadButton {
        id: time
        name: Glass.t("Calendar", "Lịch")
        x: 6
        width: root.h24 ? 54 : 84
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
        width: visible ? 116 : 0
        onTapped: root.bar.toggle("center")
        Slot { anchors.centerIn: parent; widest: "Th 7, 28 thg 12"; text: OneLook.day(root.bar.clockDate); align: Text.AlignHCenter }
    }

    HeadButton {
        id: line
        readonly property var notice: root.bar.notice
        readonly property bool song: root.hasSong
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
            GlassIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: root.bar.weatherSource.iconName; size: 20 }
            Slot {
                anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: root.weatherLine
                fades: true
            }
        }
        Kind {
            id: noticeKind
            current: line.notice !== null
            onCurrentChanged: {
                if (current && !Glass.reduced && !N.stays(line.notice))
                    bellShake.restart()
            }
            GlassIcon {
                id: bellIcon
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                transformOrigin: Item.Top
                name: N.stays(line.notice) ? "priority_high" : "notifications"
                size: 20
                color: N.stays(line.notice) ? Glass.warnInk : Glass.ink
                SequentialAnimation {
                    id: bellShake
                    NumberAnimation { target: bellIcon; property: "rotation"; to: -16; duration: 70; easing.type: Easing.OutQuad }
                    NumberAnimation { target: bellIcon; property: "rotation"; to: 14; duration: 100; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: bellIcon; property: "rotation"; to: -10; duration: 90; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: bellIcon; property: "rotation"; to: 6; duration: 80; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: bellIcon; property: "rotation"; to: 0; duration: 80; easing.type: Easing.OutQuad }
                }
            }
            Slot {
                property string last: ""
                anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: !line.notice ? last : root.noticeLine
                onTextChanged: last = text
                fades: true
            }
        }
    }
}
