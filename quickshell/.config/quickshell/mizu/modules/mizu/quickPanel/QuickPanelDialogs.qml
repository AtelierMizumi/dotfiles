import QtQuick

// Hosts QuickPanelFace's modal dropdown dialogs (Wi-Fi, Bluetooth, VolumeMixer, NightLight)
// and the PowerMenuScrim overlay.
Item {
    id: dialogs

    required property var face

    anchors.fill: parent

    NetworkDialog {
        id: networkDialog
        open: dialogs.face.networkDialogOpen
        networkOn: dialogs.face.networkOn
        networks: dialogs.face.wifiNetworks
        scanning: dialogs.face.wifiScanning
        manualScanning: dialogs.face.wifiManualScanning
        connectingSsid: dialogs.face.wifiConnectingSsid
        errorText: dialogs.face.wifiConnectError
        onCloseRequested: dialogs.face.networkDialogOpen = false
        onToggleRequested: dialogs.face.networkToggled()
        onScanRequested: dialogs.face.wifiScanRequested()
        onAdvancedRequested: dialogs.face.wifiAdvancedRequested()
        onConnectRequested: (ssid, password) => dialogs.face.wifiConnectRequested(ssid, password)
        onDisconnectRequested: ssid => dialogs.face.wifiDisconnectRequested(ssid)
    }

    BluetoothDialog {
        id: bluetoothDialog
        open: dialogs.face.bluetoothDialogOpen
        bluetoothOn: dialogs.face.bluetoothOn
        devices: dialogs.face.bluetoothDevices
        scanning: dialogs.face.bluetoothScanning
        manualScanning: dialogs.face.bluetoothManualScanning
        connectingAddress: dialogs.face.bluetoothConnectingAddress
        errorText: dialogs.face.bluetoothConnectError
        onCloseRequested: dialogs.face.bluetoothDialogOpen = false
        onToggleRequested: dialogs.face.bluetoothToggled()
        onScanRequested: dialogs.face.bluetoothScanRequested()
        onAdvancedRequested: dialogs.face.bluetoothAdvancedRequested()
        onConnectRequested: address => dialogs.face.bluetoothConnectRequested(address)
        onDisconnectRequested: address => dialogs.face.bluetoothDisconnectRequested(address)
    }

    VolumeMixerDialog {
        id: volumeMixerDialog
        open: dialogs.face.audioDialogKind !== ""
        kind: dialogs.face.audioDialogShownKind === "microphone" ? "microphone" : "speaker"
        title: dialogs.face.audioDialogShownKind === "microphone" ? "Microphone" : "Speaker"
        deviceCaption: dialogs.face.audioDialogShownKind === "microphone" ? "Input" : "Output"
        masterVolume: dialogs.face.audioDialogShownKind === "microphone" ? dialogs.face.microphoneVolume : dialogs.face.speakerVolume
        masterMuted: dialogs.face.audioDialogShownKind === "microphone" ? dialogs.face.microphoneMuted : dialogs.face.speakerMuted
        devices: dialogs.face.audioDialogShownKind === "microphone" ? dialogs.face.microphoneDevices : dialogs.face.speakerDevices
        streams: dialogs.face.audioDialogShownKind === "microphone" ? dialogs.face.microphoneStreams : dialogs.face.speakerStreams
        scanning: dialogs.face.audioDevicesScanning
        manualScanning: dialogs.face.audioDevicesManualScanning
        selectingDeviceId: dialogs.face.audioDeviceSelectingId
        onCloseRequested: dialogs.face.audioDialogKind = ""
        onScanRequested: dialogs.face.audioDeviceScanRequested()
        onMasterVolumeMoved: value => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneMasterVolumeChanged(value)
            else
                dialogs.face.speakerMasterVolumeChanged(value)
        }
        onMasterMuteToggled: {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneMasterMuteToggled()
            else
                dialogs.face.speakerMasterMuteToggled()
        }
        onDeviceSelected: id => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneDeviceSelected(id)
            else
                dialogs.face.speakerDeviceSelected(id)
        }
        onStreamVolumeChanged: (id, value) => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneStreamVolumeChanged(id, value)
            else
                dialogs.face.speakerStreamVolumeChanged(id, value)
        }
        onStreamMuteToggled: (id, muted) => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneStreamMuteToggled(id, muted)
            else
                dialogs.face.speakerStreamMuteToggled(id, muted)
        }
        onStreamDragStarted: id => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneStreamDragStarted(id)
            else
                dialogs.face.speakerStreamDragStarted(id)
        }
        onStreamDragEnded: id => {
            if (dialogs.face.audioDialogShownKind === "microphone")
                dialogs.face.microphoneStreamDragEnded(id)
            else
                dialogs.face.speakerStreamDragEnded(id)
        }
    }

    NightLightDialog {
        id: nightLightDialog
        open: dialogs.face.nightLightDialogOpen
        nightOn: dialogs.face.nightLightOn
        temperature: dialogs.face.nightLightTemperature
        autoOn: dialogs.face.nightLightAuto
        autoFrom: dialogs.face.nightLightAutoFrom
        autoTo: dialogs.face.nightLightAutoTo
        onCloseRequested: dialogs.face.nightLightDialogOpen = false
        onToggleRequested: dialogs.face.nightLightToggled()
        onTemperatureMoved: kelvin => dialogs.face.nightLightTemperatureMoved(kelvin)
        onAutoRequested: on => dialogs.face.nightLightAutoRequested(on)
        onScheduleRequested: (from, to) => dialogs.face.nightLightScheduleRequested(from, to)
    }

    PowerMenuScrim {
        id: powerScrim
        open: dialogs.face.powerMenuOpen
        onDismissRequested: dialogs.face.powerMenuOpen = false
    }
}
