import QtQuick
import Quickshell
import "../../common/functions/QuickTiles.js" as QT
import qs.modules.common
import qs.modules.mizu.launcher

// The Quick Panel's screen: pure-UI facade over the 654x1214 Figma card layout,
// delegating banner, header, toggles/sliders, notifications/edit tray, modal dialogs,
// and heads-up alert to focused sub-components.
Item {
    id: face

    // This monitor's theme: Theme.of() gives the shell's own unless the monitor has one.
    readonly property var mt: Theme.of(QsWindow.window)

    // Keeps the classic (white) look in the first dark mode; see Theme.classicFor.
    readonly property bool classicPanel: true

    property real renderScale: 1

    width: 654
    height: 1214

    // ===== data =====
    property string clockText: "00:00AM"
    property string dateText: "Sun, 20  Sep"
    property real downloadBps: 0
    property real uploadBps: 0
    property string userName: "user"
    property string hostName: "host"
    property url bannerSource: ""
    property url avatarSource: ""
    property var bannerFraming: null
    property var avatarFraming: null

    // "wifi" or "ethernet" — what the first tile is showing
    property string networkKind: "wifi"
    property bool networkOn: false
    property string networkDetail: "OFF"

    property bool bluetoothOn: false
    property bool bluetoothConnected: false
    property string bluetoothDetail: "OFF"

    property bool microphoneOn: false
    property bool speakerOn: false
    property real microphoneVolume: 0
    property real speakerVolume: 0
    property var brightnessMonitors: []
    property bool keepAwakeOn: false
    property bool notificationsOn: true
    property bool editing: false
    property bool nightLightOn: false
    property bool gameModeOn: false
    property bool darkModeOn: false
    property string darkModeName: "light"
    property string powerProfileName: "balanced"
    property bool l2dOn: false
    property string l2dDetail: ""
    property bool nightLightDialogOpen: false
    property int nightLightTemperature: 4500
    property bool nightLightAuto: false
    property int nightLightAutoFrom: 20
    property int nightLightAutoTo: 6
    property var tiles: QT.defaultTiles
    property int tileColumns: QT.defaultColumns

    // ===== Wi-Fi / Bluetooth device lists =====
    property bool networkDialogOpen: false
    property bool bluetoothDialogOpen: false
    property var wifiNetworks: []
    property bool wifiScanning: false
    property bool wifiManualScanning: false
    property string wifiConnectingSsid: ""
    property string wifiConnectError: ""
    property var bluetoothDevices: []
    property bool bluetoothScanning: false
    property bool bluetoothManualScanning: false
    property string bluetoothConnectingAddress: ""
    property string bluetoothConnectError: ""

    signal wifiScanRequested()
    signal wifiAdvancedRequested()
    signal wifiConnectRequested(string ssid, string password)
    signal wifiDisconnectRequested(string ssid)
    signal bluetoothScanRequested()
    signal bluetoothAdvancedRequested()
    signal bluetoothConnectRequested(string address)
    signal bluetoothDisconnectRequested(string address)

    // ===== audio device picker + per-app mixer =====
    property string audioDialogKind: "" // "", "speaker", or "microphone"
    property string _audioDialogShownKind: ""
    Connections {
        target: face
        function onAudioDialogKindChanged() {
            if (face.audioDialogKind !== "")
                face._audioDialogShownKind = face.audioDialogKind
        }
    }
    readonly property string audioDialogShownKind: audioDialogKind !== "" ? audioDialogKind : _audioDialogShownKind

    property var speakerDevices: []
    property var microphoneDevices: []
    property var speakerStreams: []
    property var microphoneStreams: []
    property bool audioDevicesScanning: false
    property bool audioDevicesManualScanning: false
    property string audioDeviceSelectingId: ""

    signal audioDeviceScanRequested()
    signal speakerDeviceSelected(string id)
    signal microphoneDeviceSelected(string id)
    signal speakerStreamVolumeChanged(string id, real value)
    signal speakerStreamMuteToggled(string id, bool muted)
    signal microphoneStreamVolumeChanged(string id, real value)
    signal microphoneStreamMuteToggled(string id, bool muted)
    signal speakerStreamDragStarted(string id)
    signal speakerStreamDragEnded(string id)
    signal microphoneStreamDragStarted(string id)
    signal microphoneStreamDragEnded(string id)

    property bool powerMenuOpen: false
    property var notifications: []

    property var alertEntry: null
    property bool alertShown: false
    property bool alertOnly: false

    property real visibleBottomLeft: 1214
    property real visibleBottomRight: 1214
    property real visibleExtra: 0
    property real listBottomPad: mt.quickFlat ? 46 : 40

    signal networkToggled()
    signal bluetoothToggled()
    signal microphoneToggled()
    signal speakerToggled()
    signal microphoneVolumeMoved(real value)
    signal speakerVolumeMoved(real value)
    signal brightnessMonitorMoved(string name, real value)
    signal keepAwakeToggled()
    signal notificationsToggled()
    signal editToggled()
    signal nightLightToggled()
    signal nightLightTemperatureMoved(int kelvin)
    signal nightLightAutoRequested(bool on)
    signal nightLightScheduleRequested(int from, int to)
    signal gameModeToggled()
    signal darkModeToggled()
    signal powerProfileCycled()
    signal l2dToggled()
    signal tileActionRequested(string id)
    signal tileMoveRequested(int from, int to)
    signal tileResizeRequested(int index)
    signal tileRemoveRequested(int index)
    signal tileAddRequested(string id)
    signal tileColumnsRequested(int columns)
    signal refreshRequested()
    signal settingsRequested()
    signal notificationDismissed(var key)
    signal notificationActivated(var key)
    signal notificationsDismissed(var keys)
    signal notificationsCleared()
    signal alertActivated()
    signal alertDismissRequested(var key)
    signal alertClicked(var key)
    signal panelCloseRequested()
    signal bannerPickRequested()
    signal avatarPickRequested()
    signal bannerFrameRequested()
    signal avatarFrameRequested()
    signal bannerResetRequested()
    signal avatarResetRequested()

    readonly property color placeholderGrey: mt.pSurfaceHover // #f2f2f2

    function togglePowerMenu() {
        if (face.powerMenuOpen) {
            face.powerMenuOpen = false
        } else {
            face.powerMenuOpen = true
            face.networkDialogOpen = false
            face.bluetoothDialogOpen = false
            face.nightLightDialogOpen = false
            face.audioDialogKind = ""
        }
    }

    function closeDialogs() {
        face.networkDialogOpen = false
        face.bluetoothDialogOpen = false
        face.nightLightDialogOpen = false
        face.powerMenuOpen = false
        face.audioDialogKind = ""
    }

    // ===== the phone wallpaper (LauncherLcd.qml) =====
    property string wallpaperPath: ""
    property var wallpaperFraming: null
    readonly property bool wallOn: face.wallpaperPath !== ""
    property real cardAlpha: 0.78

    LauncherLcd {
        id: wallLayer

        z: -10
        x: mt.phoneScreenInset
        y: mt.phoneScreenInset
        width: face.width - 2 * mt.phoneScreenInset
        height: face.height - 2 * mt.phoneScreenInset
        path: face.wallpaperPath
        framing: face.wallpaperFraming
        renderScale: face.renderScale
        active: face.visible
    }

    QuickPanelBanner {
        id: bannerSection
        mt: face.mt
        placeholderGrey: face.placeholderGrey
        renderScale: face.renderScale
        bannerSource: face.bannerSource
        bannerFraming: face.bannerFraming
        alertOnly: face.alertOnly
        onBannerPickRequested: face.bannerPickRequested()
        onBannerFrameRequested: face.bannerFrameRequested()
        onBannerResetRequested: face.bannerResetRequested()
        onPanelCloseRequested: face.panelCloseRequested()
    }

    QuickPanelHeader {
        id: headerSection
        mt: face.mt
        placeholderGrey: face.placeholderGrey
        renderScale: face.renderScale
        bannerInkLeft: bannerSection.bannerInkLeft
        bannerInkRight: bannerSection.bannerInkRight
        clockText: face.clockText
        dateText: face.dateText
        downloadBps: face.downloadBps
        uploadBps: face.uploadBps
        userName: face.userName
        hostName: face.hostName
        avatarSource: face.avatarSource
        avatarFraming: face.avatarFraming
        wallOn: face.wallOn
        alertOnly: face.alertOnly
        editing: face.editing
        onAvatarPickRequested: face.avatarPickRequested()
        onAvatarFrameRequested: face.avatarFrameRequested()
        onAvatarResetRequested: face.avatarResetRequested()
        onPanelCloseRequested: face.panelCloseRequested()
        onSettingsRequested: face.settingsRequested()
        onRefreshRequested: face.refreshRequested()
        onEditToggled: face.editToggled()
    }

    QuickPanelToggles {
        id: togglesSection
        mt: face.mt
        placeholderGrey: face.placeholderGrey
        wallOn: face.wallOn
        cardAlpha: face.cardAlpha
        networkKind: face.networkKind
        networkOn: face.networkOn
        networkDetail: face.networkDetail
        bluetoothOn: face.bluetoothOn
        bluetoothConnected: face.bluetoothConnected
        bluetoothDetail: face.bluetoothDetail
        microphoneOn: face.microphoneOn
        speakerOn: face.speakerOn
        microphoneVolume: face.microphoneVolume
        speakerVolume: face.speakerVolume
        brightnessMonitors: face.brightnessMonitors
        keepAwakeOn: face.keepAwakeOn
        notificationsOn: face.notificationsOn
        editing: face.editing
        nightLightOn: face.nightLightOn
        gameModeOn: face.gameModeOn
        darkModeOn: face.darkModeOn
        darkModeName: face.darkModeName
        powerProfileName: face.powerProfileName
        l2dOn: face.l2dOn
        l2dDetail: face.l2dDetail
        nightLightTemperature: face.nightLightTemperature
        nightLightAuto: face.nightLightAuto
        tiles: face.tiles
        tileColumns: face.tileColumns

        onNetworkToggled: face.networkToggled()
        onBluetoothToggled: face.bluetoothToggled()
        onMicrophoneToggled: face.microphoneToggled()
        onSpeakerToggled: face.speakerToggled()
        onMicrophoneVolumeMoved: value => face.microphoneVolumeMoved(value)
        onSpeakerVolumeMoved: value => face.speakerVolumeMoved(value)
        onBrightnessMonitorMoved: (name, value) => face.brightnessMonitorMoved(name, value)
        onKeepAwakeToggled: face.keepAwakeToggled()
        onNotificationsToggled: face.notificationsToggled()
        onNightLightToggled: face.nightLightToggled()
        onGameModeToggled: face.gameModeToggled()
        onDarkModeToggled: face.darkModeToggled()
        onPowerProfileCycled: face.powerProfileCycled()
        onL2dToggled: face.l2dToggled()
        onTileActionRequested: id => face.tileActionRequested(id)
        onPanelCloseRequested: face.panelCloseRequested()
        onTileMoveRequested: (from, to) => face.tileMoveRequested(from, to)
        onTileResizeRequested: index => face.tileResizeRequested(index)
        onTileRemoveRequested: index => face.tileRemoveRequested(index)
        onOpenDialogRequested: kind => {
            face.closeDialogs()
            if (kind === "network")
                face.networkDialogOpen = true
            else if (kind === "bluetooth")
                face.bluetoothDialogOpen = true
            else if (kind === "nightLight")
                face.nightLightDialogOpen = true
            else if (kind === "microphone" || kind === "speaker")
                face.audioDialogKind = kind
        }
    }

    QuickPanelNotifications {
        id: notificationsSection
        mt: face.mt
        faceVisible: face.visible
        wallOn: face.wallOn
        cardAlpha: face.cardAlpha
        tileExtra: togglesSection.tileExtra
        brightnessExtra: togglesSection.brightnessExtra
        editing: face.editing
        notifications: face.notifications
        visibleBottomLeft: face.visibleBottomLeft
        visibleBottomRight: face.visibleBottomRight
        visibleExtra: face.visibleExtra
        listBottomPad: face.listBottomPad
        tileColumns: face.tileColumns
        unplacedTiles: togglesSection.unplacedTiles
        canAdd: togglesSection.canAdd
        togglesRef: togglesSection

        onNotificationDismissed: key => face.notificationDismissed(key)
        onNotificationActivated: key => face.notificationActivated(key)
        onNotificationsDismissed: keys => face.notificationsDismissed(keys)
        onNotificationsCleared: face.notificationsCleared()
        onPanelCloseRequested: face.panelCloseRequested()
        onTileColumnsRequested: columns => face.tileColumnsRequested(columns)
        onTileAddRequested: id => face.tileAddRequested(id)
    }

    QuickPanelDialogs {
        face: face
    }

    QuickPanelHeadsUp {
        id: headsUpSection
        mt: face.mt
        alertEntry: face.alertEntry
        alertShown: face.alertShown
        onAlertActivated: face.alertActivated()
        onAlertDismissRequested: key => face.alertDismissRequested(key)
        onAlertClicked: key => face.alertClicked(key)
    }
}
