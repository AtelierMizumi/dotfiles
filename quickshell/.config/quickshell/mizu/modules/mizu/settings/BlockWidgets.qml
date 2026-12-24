import QtQuick
import Quickshell
import qs.services
import qs.modules.common.glass
import "../desktopWidgets/faces"

// The widgets as they look now, small. A tap puts one on the desktop or takes it away.
Item {
    id: root
    property string set: "useful"
    readonly property var all: ({
        useful: [
            { id: "clock", t: ["Clock", "Đồng hồ"], service: ClockService, face: clock, w: 468, h: 212 },
            { id: "weather", t: ["Weather", "Thời tiết"], service: WeatherCardService, face: weather, w: 392, h: 176 },
            { id: "calendar", t: ["Calendar", "Lịch"], service: CalendarCardService, face: calendar, w: 392, h: 316 },
            { id: "today", t: ["Today", "Hôm nay"], service: TodoService, face: today, w: 392, h: 196 },
            { id: "lyrics", t: ["Lyrics", "Lời hát"], service: LyricsService, icon: "lyrics" },
            { id: "profile", t: ["Profile", "Hồ sơ"], service: UserCardService, face: profile, w: 392, h: 172 },
            { id: "notes", t: ["Sticky notes", "Ghi chú"], service: NotesService, icon: "sticky_note_2" }
        ],
        decor: [
            { id: "disc", t: ["Record", "Đĩa nhạc"], service: DecorService.disc, face: disc, w: 392, h: 176 },
            { id: "sky", t: ["Sky", "Bầu trời"], service: DecorService.sky, face: sky, w: 392, h: 176 },
            { id: "photo", t: ["Picture frame", "Khung ảnh"], service: DecorService.photo, face: photo, w: 392, h: 248 }
        ]
    })
    readonly property var items: all[set]
    readonly property int cellW: Math.floor((width - 3 * 16) / 4)
    implicitHeight: Math.ceil(items.length / 4) * 164

    SystemClock { id: minute; precision: SystemClock.Minutes }
    MediaSource { id: tunes }
    WeatherSource { id: reading; polling: true }
    Component { id: clock; ClockFace { now: minute.date } }
    Component { id: weather; WeatherFace { source: reading } }
    Component { id: calendar; CalendarFace { today: minute.date; small: true } }
    Component { id: today; TodayFace { now: minute.date; small: true } }
    Component { id: profile; ProfileFace { now: minute.date } }
    Component { id: disc; DiscFace { media: tunes } }
    Component { id: sky; SkyFace { now: minute.date; rise: reading.sunriseText; set: reading.sunsetText; asking: reading.loading } }
    Component { id: photo; PhotoFace { now: minute.date; folder: SettingsService.get("widgets.photoFolder") || WallpaperService.directory; skipped: DecorService.skipped } }

    Repeater {
        model: root.items
        Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: modelData.service.shown
            x: (index % 4) * (root.cellW + 16)
            y: Math.floor(index / 4) * 164
            width: root.cellW; height: 152
            scale: press.down ? (1 + Glass.pressed) / 2 : 1
            Behavior on scale { Bounce { down: press.down } }

            Rectangle { width: parent.width; height: 122; radius: 26; color: press.containsMouse ? Glass.fillHover : Glass.fill }
            // Drawn at its real size and then made small, so that everything in it keeps its proportions.
            Item {
                id: small
                readonly property real k: cell.modelData.face ? Math.min((cell.width - 24) / cell.modelData.w, 104 / cell.modelData.h) : 1
                visible: cell.modelData.face !== undefined
                enabled: false
                width: cell.modelData.w ?? 0; height: cell.modelData.h ?? 0
                x: Math.round((cell.width - width * k) / 2); y: Math.round((122 - height * k) / 2)
                scale: k
                transformOrigin: Item.TopLeft
                opacity: cell.on ? 1 : 0.55
                layer.enabled: true
                layer.smooth: true
                layer.mipmap: true
                Loader { anchors.fill: parent; sourceComponent: cell.modelData.face ?? null }
            }
            GlassIcon { visible: !small.visible; x: Math.round((cell.width - width) / 2); y: Math.round((122 - height) / 2); name: cell.modelData.icon ?? ""; size: 44; opacity: cell.on ? 1 : 0.55 }
            Rectangle {
                x: cell.width - 36; y: 8
                width: 28; height: 28; radius: 14
                color: cell.on ? Glass.active : Glass.tintDeep
                GlassIcon { anchors.centerIn: parent; name: cell.on ? "check" : "add"; color: cell.on ? Glass.blue : Glass.ink }
            }
            GlassText { x: 6; y: 128; width: parent.width - 12; text: Glass.t(cell.modelData.t[0], cell.modelData.t[1]); strong: true }
            FocusMark { shown: press.activeFocus; radius: 30 }
            PressArea {
                id: press
                anchors.fill: parent
                holds: false
                cursorShape: Qt.PointingHandCursor
                onTapped: cell.modelData.service.setShown(!cell.on)
                Accessible.role: Accessible.CheckBox
                Accessible.name: Glass.t(cell.modelData.t[0], cell.modelData.t[1])
                Accessible.checked: cell.on
            }
        }
    }
}
