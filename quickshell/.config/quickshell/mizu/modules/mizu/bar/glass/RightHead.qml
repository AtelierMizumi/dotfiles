import QtQuick
import qs.services
import qs.modules.common.glass
import "../../../common/glass/SlotText.js" as T
import "BarGlyphs.js" as Glyphs

// Load, state and the bell. Every figure has the room of its widest value.
Item {
    id: root
    required property var bar
    property bool wide: true
    readonly property var marks: ({ load: load, cpu: cpu, mem: mem, down: down, up: up, status: status, privacy: privacy, bell: bell })
    readonly property var figures: root.bar.data_
    readonly property bool comma: SettingsService.get("system.language") !== "en"

    component Figure: Row {
        property string label: ""
        property alias text: value.text
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter
        GlassText { anchors.verticalCenter: parent.verticalCenter; text: parent.label; size: Glass.textSmall; soft: true }
        Slot { id: value; widest: "100%"; align: Text.AlignRight }
    }
    component Rate: Row {
        id: rate
        property string icon: ""
        property real bps: 0
        readonly property var shown: T.rate(bps, root.comma)
        spacing: 3
        anchors.verticalCenter: parent.verticalCenter
        GlassIcon { anchors.verticalCenter: parent.verticalCenter; name: rate.icon; size: 16; width: 14; color: Glass.inkSoft }
        Slot { widest: "99,9"; text: rate.shown.value; align: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter }
        Slot { widest: "MB/s"; text: rate.shown.unit; size: Glass.textSmall; soft: true; anchors.verticalCenter: parent.verticalCenter }
    }

    HeadButton {
        id: load
        visible: root.bar.shows("resources")
        name: Glass.t("System load", "Thông số máy")
        x: 6
        width: visible ? (root.wide ? 372 : 172) : 0
        lit: root.bar.openSide === "right"
        onTapped: root.bar.toggle("right")
        Row {
            anchors.centerIn: parent
            height: parent.height
            spacing: 10
            Figure { id: cpu; label: "CPU"; text: T.percent(root.figures.cpu) }
            Figure { id: mem; label: "RAM"; text: T.percent(root.figures.mem) }
            Rate { id: down; visible: root.wide; icon: "arrow_downward"; bps: root.figures.down }
            Rate { id: up; visible: root.wide; icon: "arrow_upward"; bps: root.figures.up }
        }
    }

    HeadButton {
        id: status
        visible: root.bar.shows("status")
        name: Glass.t("Control centre", "Trung tâm điều khiển")
        x: load.x + load.width
        width: visible ? 113 : 0
        lit: root.bar.phone.open && root.bar.phone.targetScreen === root.bar.screen
        onTapped: root.bar.phone.toggleOn(root.bar.screen)
        Row {
            anchors.centerIn: parent
            spacing: 9
            component State: GlassIcon {
                property string how: "on"
                opacity: how === "on" ? 1 : (how === "idle" ? 0.7 : 0.4)
                Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
            }
            State { name: StatusIconsService.networkIcon; how: StatusIconsService.networkState }
            State { name: StatusIconsService.bluetoothIcon; how: StatusIconsService.bluetoothState }
            State { name: StatusIconsService.speakerState === "off" ? "volume_off" : "volume_up"; how: StatusIconsService.speakerState }
            State {
                readonly property var source: root.bar.batterySource
                name: source.available ? Glyphs.battery(source.percentage, source.isCharging) : "power"
                color: source.isLow ? Glass.warnInk : Glass.ink
            }
        }
        // Privacy dot overlaid on the corner: zero empty hole while nothing records, zero jump when a mic starts.
        Rectangle {
            id: privacy
            visible: root.bar.shows("privacy")
            x: parent.width - 10
            y: 2
            width: 8; height: 8; radius: 4
            color: Glass.red
            opacity: (BarProbe.fake.mic ?? PrivacyService.active) ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        }
    }

    HeadButton {
        id: bell
        readonly property int unread: BarProbe.fake.unread ?? (root.bar.phone.notificationSource ? root.bar.phone.notificationSource.count : 0)
        readonly property bool quiet: (root.bar.phone.notificationSource?.held ?? false) || !(root.bar.phone.source?.notificationsOn ?? true)
        visible: root.bar.shows("notifications")
        name: Glass.t("Notifications", "Thông báo") + (unread > 0 ? " " + unread : "")
        x: status.x + status.width
        width: visible ? 46 : 0
        onTapped: root.bar.phone.toggleOn(root.bar.screen, "notes")
        GlassIcon { x: 4; anchors.verticalCenter: parent.verticalCenter; name: bell.quiet ? "notifications_off" : "notifications"; opacity: bell.quiet ? 0.6 : 1 }
        Slot { x: 25; anchors.verticalCenter: parent.verticalCenter; widest: "9+"; text: T.count(bell.unread); size: Glass.textSmall; strong: true }
    }
}
