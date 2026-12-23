import QtQuick
import qs.modules.common
import qs.modules.mizu.quickPanel

// The Wi-Fi, Bluetooth, sound and Night Light lists: the Quick Panel's own dialogs, shown on this phone's display.
// They were drawn for a screen 616 units wide between its bezels; this scales that to ours.
Item {
    id: root

    required property var phone
    readonly property var source: phone.source
    readonly property bool busy: networkDialogOpen || bluetoothDialogOpen || nightLightDialogOpen || audioDialogKind !== ""

    readonly property real inset: Theme.phoneScreenInset
    readonly property real fit: 420 / (654 - 2 * inset)
    x: -inset * fit
    y: -inset * fit
    width: 654
    height: 917 / fit + 2 * inset
    transformOrigin: Item.TopLeft
    scale: fit

    function dismiss() {
        networkDialogOpen = false
        bluetoothDialogOpen = false
        nightLightDialogOpen = false
        audioDialogKind = ""
    }

    // ===== what QuickPanelDialogs.qml reads =====
    property bool networkDialogOpen: false
    property bool bluetoothDialogOpen: false
    property bool nightLightDialogOpen: false
    property bool powerMenuOpen: false
    property string audioDialogKind: ""
    property string audioDialogShownKind: ""
    readonly property bool networkOn: source.networkOn
    readonly property bool bluetoothOn: source.bluetoothOn
    readonly property real speakerVolume: source.speakerVolume
    readonly property bool speakerMuted: !source.speakerOn
    readonly property real microphoneVolume: source.microphoneVolume
    readonly property bool microphoneMuted: !source.microphoneOn
    readonly property var wifiNetworks: source.wifiNetworks
    readonly property bool wifiScanning: source.wifiScanning
    readonly property bool wifiManualScanning: source.wifiManualScanning
    readonly property string wifiConnectingSsid: source.wifiConnectingSsid
    readonly property string wifiConnectError: source.wifiConnectError
    readonly property var bluetoothDevices: source.bluetoothDevices
    readonly property bool bluetoothScanning: source.bluetoothScanning
    readonly property bool bluetoothManualScanning: source.bluetoothManualScanning
    readonly property string bluetoothConnectingAddress: source.bluetoothConnectingAddress
    readonly property string bluetoothConnectError: source.bluetoothConnectError
    readonly property var speakerDevices: source.speakerDevices
    readonly property var microphoneDevices: source.microphoneDevices
    readonly property var speakerStreams: source.speakerStreams
    readonly property var microphoneStreams: source.microphoneStreams
    readonly property bool audioDevicesScanning: source.audioDevicesScanning
    readonly property bool audioDevicesManualScanning: source.audioDevicesManualScanning
    readonly property var audioDeviceSelectingId: source.audioDeviceSelectingId
    readonly property bool nightLightOn: source.nightLightOn
    readonly property int nightLightTemperature: source.nightLightTemperature
    readonly property bool nightLightAuto: source.nightLightAuto
    readonly property int nightLightAutoFrom: source.nightLightAutoFrom
    readonly property int nightLightAutoTo: source.nightLightAutoTo

    onNetworkDialogOpenChanged: {
        source.networkDialogOpen = networkDialogOpen
        if (networkDialogOpen)
            source.scanWifi(false)
    }
    onBluetoothDialogOpenChanged: {
        source.bluetoothDialogOpen = bluetoothDialogOpen
        if (bluetoothDialogOpen)
            source.scanBluetooth()
    }
    onAudioDialogKindChanged: {
        source.audioMixerActive = audioDialogKind !== ""
        if (audioDialogKind !== "") {
            audioDialogShownKind = audioDialogKind
            source.scanAudioDevices()
        }
    }
    Component.onDestruction: dismiss()

    // ===== what it asks for =====
    function networkToggled() { source.toggleNetwork() }
    function bluetoothToggled() { source.toggleBluetooth() }
    function speakerMasterVolumeChanged(value) { source.setSpeakerVolume(value) }
    function microphoneMasterVolumeChanged(value) { source.setMicrophoneVolume(value) }
    function speakerMasterMuteToggled() { source.toggleSpeaker() }
    function microphoneMasterMuteToggled() { source.toggleMicrophone() }
    function wifiScanRequested() { source.scanWifi(true, true) }
    function wifiConnectRequested(ssid, password) { source.connectWifi(ssid, password) }
    function wifiDisconnectRequested(ssid) { source.disconnectWifi(ssid) }
    function wifiAdvancedRequested() { source.openNetworkSettings(); phone.close() }
    function bluetoothScanRequested() { source.scanBluetooth(true) }
    function bluetoothConnectRequested(address) { source.connectBluetoothDevice(address) }
    function bluetoothDisconnectRequested(address) { source.disconnectBluetoothDevice(address) }
    function bluetoothAdvancedRequested() { source.openBluetoothSettings(); phone.close() }
    function audioDeviceScanRequested() { source.scanAudioDevices(true) }
    function speakerDeviceSelected(id) { source.setDefaultSink(id) }
    function microphoneDeviceSelected(id) { source.setDefaultSource(id) }
    function speakerStreamVolumeChanged(id, value) { source.setStreamVolume("sink-input", id, value) }
    function microphoneStreamVolumeChanged(id, value) { source.setStreamVolume("source-output", id, value) }
    function speakerStreamMuteToggled(id, muted) { source.setStreamMuted("sink-input", id, muted) }
    function microphoneStreamMuteToggled(id, muted) { source.setStreamMuted("source-output", id, muted) }
    function speakerStreamDragStarted(id) { source.beginStreamDrag("sink-input", id) }
    function microphoneStreamDragStarted(id) { source.beginStreamDrag("source-output", id) }
    function speakerStreamDragEnded(id) { source.endStreamDrag("sink-input", id) }
    function microphoneStreamDragEnded(id) { source.endStreamDrag("source-output", id) }
    function nightLightToggled() { source.toggleNightLight() }
    function nightLightTemperatureMoved(kelvin) { source.setNightLightTemperature(kelvin) }
    function nightLightAutoRequested(on) { source.setNightLightAuto(on) }
    function nightLightScheduleRequested(from, to) { source.setNightLightSchedule(from, to) }

    QuickPanelDialogs { face: root }
}
