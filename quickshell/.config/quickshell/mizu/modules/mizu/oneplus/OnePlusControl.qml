import QtQuick
import Quickshell.Widgets
import qs.services
import qs.modules.common.widgets
import qs.modules.mizu.bar

// The control centre. A tap switches; a long press or a right click opens the list behind it.
Item {
    id: root

    required property var phone
    required property var dialogs
    property string clock: ""
    property string day: ""
    readonly property var source: phone.source

    MediaSource { id: media }

    // This monitor's own brightness when it can be set, else the first one that can.
    readonly property var monitor: {
        const all = root.source.brightnessMonitors
        return all.find(m => m.name === root.phone.screenName) ?? all[0] ?? null
    }

    OneClock { id: time; x: 24; y: 58; text: root.clock; size: 40 }
    OneText {
        anchors { left: time.right; leftMargin: 12; baseline: time.baseline }
        text: root.day
        color: OneLook.inkSoft
    }

    component HeadKey: MouseArea {
        property alias name: glyph.name
        width: 40
        height: 40
        MaterialIcon { id: glyph; anchors.centerIn: parent; size: 23; color: OneLook.ink; opacity: parent.pressed ? 0.6 : 1 }
    }

    Row {
        anchors { right: parent.right; rightMargin: 14 }
        y: 72
        HeadKey { name: "settings"; onClicked: root.phone.openSettings() }
        HeadKey { name: "power_settings_new"; onClicked: root.phone.openPower() }
    }

    component Wide: OneGlass {
        id: wide
        property string icon: ""
        property string title: ""
        property string detail: ""
        width: 183
        height: 86
        radius: 43

        Rectangle {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 56
            height: 56
            radius: 28
            color: Qt.rgba(1, 1, 1, 0.22)
            MaterialIcon { anchors.centerIn: parent; name: wide.icon; size: 27; fill: 1; color: OneLook.ink }
        }
        OneText { x: 82; y: 21; width: 88; text: wide.title; size: 16; strong: true }
        OneText { x: 82; y: 44; width: 88; text: wide.detail; size: 13; color: OneLook.inkSoft }
    }

    Wide {
        x: 22
        y: 128
        icon: root.source.networkKind === "ethernet" ? "settings_ethernet" : on ? "wifi" : "wifi_off"
        title: root.source.networkKind === "ethernet" ? "Ethernet" : "Wi-Fi"
        detail: !on ? OneLook.t("Off", "Tắt") : root.source.networkKind === "wifi" && root.source.wifiName === ""
            ? OneLook.t("Not connected", "Chưa kết nối") : root.source.networkDetail
        on: root.source.networkOn
        onTapped: if (root.source.networkKind !== "ethernet") root.source.toggleNetwork()
        onHeld: if (root.source.networkKind !== "ethernet") root.dialogs.networkDialogOpen = true
    }

    Wide {
        x: 22
        y: 225
        icon: on ? "bluetooth" : "bluetooth_disabled"
        title: "Bluetooth"
        detail: !on ? OneLook.t("Off", "Tắt") : root.source.bluetoothDevice !== "" ? root.source.bluetoothDevice : OneLook.t("On", "Bật")
        on: root.source.bluetoothOn
        onTapped: root.source.toggleBluetooth()
        onHeld: root.dialogs.bluetoothDialogOpen = true
    }

    ClippingRectangle {
        x: 216
        y: 128
        width: 183
        height: 183
        radius: 34
        color: OneLook.glass

        Image {
            anchors.fill: parent
            source: media.artUrl
            sourceSize { width: 366; height: 366 }
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            visible: media.artUrl !== ""
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.55) }
                GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.30) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.60) }
            }
        }
        OneText { x: 18; y: 18; width: 147; text: media.present ? media.title : OneLook.t("Nothing playing", "Chưa phát gì"); size: 16; strong: true }
        OneText { x: 18; y: 41; width: 147; text: media.artist; size: 13; color: OneLook.inkSoft }
        BarDots {
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 8 }
            visible: media.present && media.playing
            active: media.playing && root.phone.open
            calm: 1.0
            columns: 12
            rows: 4
            onColor: OneLook.ink
            offColor: Qt.rgba(1, 1, 1, 0.18)
        }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
            opacity: media.present ? 1 : 0.4
            enabled: media.present
            HeadKey { width: 50; height: 50; name: "skip_previous"; onClicked: media.previous() }
            HeadKey { width: 50; height: 50; name: media.playing ? "pause" : "play_arrow"; onClicked: media.togglePlaying() }
            HeadKey { width: 50; height: 50; name: "skip_next"; onClicked: media.next() }
        }
    }

    OneSlider {
        x: 22
        y: 322
        icon: "brightness_6"
        enabled: root.monitor !== null
        opacity: enabled ? 1 : 0.4
        value: root.monitor ? root.monitor.percent : 0
        onMoved: percent => root.source.setMonitorBrightness(root.monitor.name, percent)
        onHeld: root.phone.openSettings(root.phone.targetScreen, "display")
    }

    OneSlider {
        x: 119
        y: 322
        icon: root.source.speakerOn ? "volume_up" : "volume_off"
        value: root.source.speakerVolume
        onMoved: percent => root.source.setSpeakerVolume(percent)
        onHeld: root.dialogs.audioDialogKind = "speaker"
    }

    component Round: Item {
        id: round
        property string icon: ""
        property string label: ""
        property bool on: false
        property bool named: true
        signal tapped()
        signal held()
        width: 86
        height: 86

        OneGlass {
            anchors.fill: parent
            radius: 43
            on: round.on
            onTapped: round.tapped()
            onHeld: round.held()
            MaterialIcon { anchors.centerIn: parent; name: round.icon; size: 29; fill: round.on ? 1 : 0; color: OneLook.ink }
        }
        OneText { visible: round.named; y: 90; width: 86; horizontalAlignment: Text.AlignHCenter; text: round.label; size: 12; color: OneLook.inkSoft }
    }

    // Beside the sliders: the four most used, by their pictures alone.
    Round { x: 216; y: 322; named: false; on: root.source.darkModeOn; onTapped: root.source.toggleDarkMode()
        icon: root.source.darkModeName === "auto" ? "brightness_auto" : root.source.darkModeName === "light" ? "light_mode" : "dark_mode" }
    Round { x: 313; y: 322; named: false; icon: "do_not_disturb_on"; on: !root.source.notificationsOn; onTapped: root.source.toggleNotifications() }
    Round { x: 216; y: 419; named: false; icon: "nightlight"; on: root.source.nightLightOn; onTapped: root.source.toggleNightLight(); onHeld: root.dialogs.nightLightDialogOpen = true }
    Round { x: 313; y: 419; named: false; icon: "coffee"; on: root.source.keepAwakeOn; onTapped: root.source.toggleKeepAwake() }

    Round { x: 22; y: 530; icon: root.source.microphoneOn ? "mic" : "mic_off"; label: OneLook.t("Mic", "Micro"); on: root.source.microphoneOn
        onTapped: root.source.toggleMicrophone(); onHeld: root.dialogs.audioDialogKind = "microphone" }
    Round { x: 119; y: 530; icon: "screenshot_region"; label: OneLook.t("Screenshot", "Chụp"); onTapped: root.phone.snip() }
    Round { x: 216; y: 530; icon: "sports_esports"; label: OneLook.t("Game mode", "Chơi game"); on: root.source.gameModeOn; onTapped: root.source.toggleGameMode() }
    Round { x: 313; y: 530; on: root.source.powerProfileName !== "balanced"; onTapped: root.source.cyclePowerProfile()
        icon: root.source.powerProfileName === "saver" ? "energy_savings_leaf" : root.source.powerProfileName === "performance" ? "speed" : "balance"
        label: root.source.powerProfileName === "saver" ? OneLook.t("Saver", "Tiết kiệm") : root.source.powerProfileName === "performance" ? OneLook.t("Fast", "Hiệu năng") : OneLook.t("Balanced", "Cân bằng") }
    Round { x: 22; y: 642; icon: "animation"; label: "Live2D"; on: root.source.l2dOn; onTapped: root.source.toggleL2d() }
    Round { x: 119; y: 642; icon: "wallpaper"; label: OneLook.t("Wallpaper", "Hình nền"); onTapped: WallpaperService.next(1) }
    Round { x: 216; y: 642; icon: "content_paste"; label: OneLook.t("Clipboard", "Clipboard"); onTapped: root.phone.openClipboard() }
    Round { x: 313; y: 642; icon: "lock"; label: OneLook.t("Lock", "Khoá"); onTapped: root.phone.lock() }

    // Extra quick toggles pinned from Settings long-press / right-click context menu.
    readonly property var pinnedCatalog: ({
        notifications: { icon: root.source.notificationsOn ? "notifications_active" : "notifications_off", label: OneLook.t("Notify", "Thông báo"), on: root.source.notificationsOn, act: () => root.source.toggleNotifications() },
        nightlight:    { icon: "nightlight", label: OneLook.t("Night", "Đèn đêm"), on: root.source.nightLightOn, act: () => root.source.toggleNightLight() },
        keepawake:     { icon: "coffee", label: OneLook.t("Awake", "Giữ sáng"), on: root.source.keepAwakeOn, act: () => root.source.toggleKeepAwake() },
        gamemode:      { icon: "sports_esports", label: OneLook.t("Game", "Chơi game"), on: root.source.gameModeOn, act: () => root.source.toggleGameMode() },
        bar:           { icon: "visibility", label: OneLook.t("Bar", "Thanh bar"), on: SettingsService.flag("bar.visible"), act: () => SettingsService.toggle("bar.visible") }
    })
    readonly property var pinnedItems: {
        const raw = SettingsService.get("control.pinned")
        if (!Array.isArray(raw))
            return []
        return raw.map(id => root.pinnedCatalog[id]).filter(Boolean).slice(0, 4)
    }

    Row {
        x: 22
        y: 768
        spacing: 8
        visible: root.pinnedItems.length > 0

        Repeater {
            model: root.pinnedItems

            delegate: OneGlass {
                required property var modelData
                width: Math.max(82, Math.floor((377 - (root.pinnedItems.length - 1) * 8) / root.pinnedItems.length))
                height: 36
                radius: 18
                on: modelData.on
                onTapped: modelData.act()

                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    MaterialIcon { anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: 16; color: OneLook.ink }
                    OneText { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; size: 12; color: OneLook.ink }
                }
            }
        }
    }
}
