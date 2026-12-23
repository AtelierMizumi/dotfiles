import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common.glass
import "TileCatalog.js" as C

// The control centre. A tap switches; a hold or a right click opens the details beside the phone. The tiles come from
// TileCatalog.js, what they do is in `acts`.
Item {
    id: root

    required property var phone
    property string clock: ""
    property string day: ""
    readonly property var source: phone.source

    // Brightness slider scope: "all" adjusts every monitor proportionally; default targets the internal eDP panel.
    readonly property bool brightAll: SettingsService.get("brightness.scope") === "all"
    readonly property var monitor: {
        const all = root.source.brightnessMonitors
        return all.find(m => m.name.startsWith("eDP-")) ?? all.find(m => !m.ddc) ?? all.find(m => m.name === root.phone.screenName) ?? all[0] ?? null
    }

    readonly property var side: phone.win ? phone.win.side : null
    readonly property string openId: side ? side.openId : ""
    function details(id, item, how) { side.show(id, item, how) }

    // ===== what the tiles do =====
    // `on`: white. `tap` may return a word, which stands under the tile for a moment: what it is now.
    readonly property var languages: ({ vi: OneLook.t("Vietnamese", "Tiếng Việt"), en: "English", ja: OneLook.t("Japanese", "Tiếng Nhật") })
    readonly property var acts: ({
        vpn: { there: VpnService.available, on: VpnService.active !== "", service: VpnService, tap: () => VpnService.toggle() },
        eq: { there: EqService.available, on: EqService.onHeadphones, service: EqService,
            tap: item => EqService.next() ? OneLook.preset(EqService.preset.label) : root.details("eq", item) },
        mic: { there: true, on: root.source.microphoneOn, icon: root.source.microphoneOn ? "mic" : "mic_off", tap: () => root.source.toggleMicrophone() },
        screens: { there: DisplayModeService.available, on: DisplayModeService.mode !== "" && DisplayModeService.mode !== "pc", service: DisplayModeService,
            tap: item => DisplayModeService.connected ? DisplayModeService.use(DisplayModeService.mode === "pc" ? "extend" : "pc") : root.details("screens", item) },
        game: { there: true, on: root.source.gameModeOn, tap: () => root.source.toggleGameMode() },
        typing: { there: InputMethodService.available, on: InputMethodService.language(InputMethodService.current) !== "en", service: InputMethodService,
            tap: () => { InputMethodService.next(); return root.languages[InputMethodService.language(InputMethodService.current)] ?? InputMethodService.current } },
        quiet: { there: true, on: !root.source.notificationsOn, tone: Glass.red, tap: () => root.source.toggleNotifications() },
        eyes: { there: true, on: root.source.nightLightOn, tone: Glass.amber, tap: () => root.source.toggleNightLight() },
        capture: { there: true, on: false, tap: () => root.phone.snip() },
        l2d: { there: l2dUnit.there, on: root.source.l2dOn, tap: () => root.source.toggleL2d() },
        waydroid: { there: WaydroidService.available, on: WaydroidService.running, service: WaydroidService,
            tap: item => WaydroidService.running ? root.details("waydroid", item, { stop: true }) : WaydroidService.start() },
        phone: { there: true, on: false, tap: item => root.details("phone", item) }
    })
    readonly property var saved: SettingsService.get("control.tiles")
    readonly property var available: C.ids().filter(id => root.acts[id].there)
    readonly property string order: C.order(saved, available).join()      // text: it only changes when the order does

    // The toggles that Settings used to pin in a row of their own, once.
    function adoptPins() {
        const pinned = SettingsService.get("control.pinned")
        if (!SettingsService.loaded || !Array.isArray(pinned) || pinned.length === 0)
            return
        SettingsService.set("control.tiles", C.adopt(root.saved, pinned))
        SettingsService.set("control.pinned", [])
    }
    Component.onCompleted: adoptPins()
    Connections { target: SettingsService; function onLoadedChanged() { root.adoptPins() } }

    FileView {
        id: l2dUnit
        property bool there: false
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/systemd/user/mizu-l2d-wall.service"
        printErrors: false
        onLoaded: there = true
        onLoadFailed: there = false
    }

    property string saidBy: ""
    property string said: ""
    function say(id, word) {
        saidBy = id
        said = word
        hush.restart()
    }
    Timer { id: hush; interval: 1600; onTriggered: root.saidBy = "" }

    // ===== head =====
    OneClock { id: time; x: 26; y: 57; text: root.clock; size: 40; weight: 560 }
    GlassText { anchors { left: time.right; leftMargin: 12; verticalCenter: time.verticalCenter } text: root.day; soft: true }
    Row {
        anchors { right: parent.right; rightMargin: 26 }
        y: 60
        spacing: 9
        OneKey { icon: "settings"; name: OneLook.t("Settings", "Cài đặt"); onTapped: root.phone.openSettings() }
        OneKey { icon: "power_settings_new"; name: OneLook.t("Power", "Nguồn"); onTapped: root.phone.openPower() }
    }

    // ===== the large controls =====
    OneWide {
        id: wifi
        readonly property bool cable: root.source.networkKind === "ethernet"
        objectName: "tile:wifi"
        x: 22
        y: 122
        icon: cable ? "settings_ethernet" : on ? "wifi" : "wifi_off"
        title: cable ? "Ethernet" : "Wi-Fi"
        detail: !on ? OneLook.t("Off", "Tắt") : !cable && root.source.wifiName === "" ? OneLook.t("Not connected", "Chưa kết nối") : root.source.networkDetail
        on: root.source.networkOn
        lent: root.openId === "wifi"
        onTapped: cable ? root.details("wifi", wifi) : root.source.toggleNetwork()
        onHeld: root.details("wifi", wifi)
    }
    OneWide {
        id: bluetooth
        objectName: "tile:bluetooth"
        x: 22
        y: 218
        icon: on ? "bluetooth" : "bluetooth_disabled"
        title: "Bluetooth"
        detail: !on ? OneLook.t("Off", "Tắt") : root.source.bluetoothDevice !== "" ? root.source.bluetoothDevice : OneLook.t("On", "Bật")
        on: root.source.bluetoothOn
        lent: root.openId === "bluetooth"
        onTapped: root.source.toggleBluetooth()
        onHeld: root.details("bluetooth", bluetooth)
    }
    GlassSlider {
        id: light
        objectName: "slider:light"
        x: 218
        y: 122
        vertical: true
        expandable: true
        icon: root.brightAll ? "brightness_7" : "brightness_6"
        tone: Glass.amber
        enabled: root.monitor !== null
        value: root.brightAll ? root.source.brightness : (root.monitor ? root.monitor.percent : 0)
        onMoved: percent => {
            if (root.brightAll)
                root.source.setGlobalBrightness(percent)
            else
                root.source.setMonitorBrightness(root.monitor.name, percent)
        }
        onHeld: root.details("screens", light)
    }
    GlassSlider {
        id: loud
        objectName: "slider:loud"
        x: 314
        y: 122
        vertical: true
        expandable: true
        icon: root.source.speakerOn ? "volume_up" : "volume_off"
        value: root.source.speakerVolume
        onMoved: percent => {
            if (!root.source.speakerOn)
                root.source.toggleSpeaker()
            root.source.setSpeakerVolume(percent)
        }
        onHeld: root.details("eq", loud)
    }

    OnePlayer { x: 22; y: 314; awake: root.visible && root.phone.open }

    // ===== the tiles =====
    Repeater {
        model: root.order === "" ? [] : root.order.split(",")

        GlassToggle {
            id: tile
            required property string modelData
            required property int index
            readonly property var info: C.tile(modelData)
            readonly property var act: root.acts[modelData]

            objectName: "tile:" + modelData
            x: 22 + 94 * (index % 4)
            y: 472 + 122 * Math.floor(index / 4)
            width: 94
            icon: act.icon ?? info.icon
            tone: act.tone ?? Glass.blue
            on: act.on
            expandable: true
            lent: root.openId === modelData
            label: root.saidBy === modelData ? root.said
                : act.service?.error ? OneLook.t("Failed", "Không được")
                : act.service?.busy ? OneLook.t("Wait…", "Đang đổi…") : OneLook.t(info.en, info.vi)
            onTapped: {
                const word = act.tap(tile)
                if (typeof word === "string")
                    root.say(modelData, word)
            }
            onHeld: root.details(modelData, tile)
        }
    }
}
