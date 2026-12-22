import QtQuick
import "../../common/functions/QuickTiles.js" as QT
import qs.modules.common.widgets

// QuickPanel toggles card, customizable QuickTiles grid (drag/drop, resize, remove),
// and per-monitor BrightnessSliders.
Item {
    id: toggles

    required property var mt
    required property color placeholderGrey

    property bool wallOn: false
    property real cardAlpha: 0.78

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
    property int nightLightTemperature: 4500
    property bool nightLightAuto: false
    property var tiles: QT.defaultTiles
    property int tileColumns: QT.defaultColumns

    signal networkToggled()
    signal bluetoothToggled()
    signal microphoneToggled()
    signal speakerToggled()
    signal microphoneVolumeMoved(real value)
    signal speakerVolumeMoved(real value)
    signal brightnessMonitorMoved(string name, real value)
    signal keepAwakeToggled()
    signal notificationsToggled()
    signal nightLightToggled()
    signal gameModeToggled()
    signal darkModeToggled()
    signal powerProfileCycled()
    signal l2dToggled()
    signal tileActionRequested(string id)
    signal panelCloseRequested()
    signal tileMoveRequested(int from, int to)
    signal tileResizeRequested(int index)
    signal tileRemoveRequested(int index)
    signal openDialogRequested(string kind)

    x: 0
    y: 0
    width: 654
    height: 1214

    // ===== button grid =====
    readonly property var tileLayout: QT.pack(toggles.tiles, toggles.tileColumns, mt.quickFlat)
    property real tileExtra: tileLayout.height - QT.baseGridHeight
    Behavior on tileExtra {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    // While a button is being dragged: the index of the slot it would land
    // in if let go now (-1 when nothing is being dragged).
    property int dropIndex: -1

    // The catalog buttons that aren't on the panel right now, for the add
    // tray in edit mode; and whether one more small button would still fit.
    readonly property var unplacedTiles: QT.catalog.filter(id => !toggles.tiles.some(t => t.id === id))
    readonly property bool canAdd: QT.fits(toggles.tiles.concat([{ id: "_", size: "small" }]), toggles.tileColumns)

    // Would the resize badge do anything for the button at `index`?
    function canResize(index) {
        if (index < 0 || index >= toggles.tiles.length)
            return false
        return QT.nextSize(toggles.tiles, index, toggles.tileColumns) !== toggles.tiles[index].size
    }

    // Does the badge grow the button (open-out icon) or shrink it?
    function resizeGrows(index) {
        if (index < 0 || index >= toggles.tiles.length)
            return true
        const next = QT.nextSize(toggles.tiles, index, toggles.tileColumns)
        return QT.unitsOf(next) > QT.unitsOf(toggles.tiles[index].size)
    }

    // Would `columns` buttons per row still fit under the row limit?
    function canColumns(columns) {
        return QT.fits(toggles.tiles, columns)
    }

    // The slot whose centre is nearest the pointer (face coordinates).
    function tileSlotNear(px, py) {
        const slots = toggles.tileLayout.slots
        let best = -1
        let bestD = 1e12
        for (let i = 0; i < slots.length; i++) {
            const cx = 67 + slots[i].x + slots[i].w / 2
            const cy = 373 + slots[i].y + slots[i].rowH / 2
            const d = (px - cx) * (px - cx) + (py - cy) * (py - cy)
            if (d < bestD) {
                bestD = d
                best = i
            }
        }
        return best
    }

    function tileName(id) {
        switch (id) {
        case "network": return toggles.networkKind === "ethernet" ? "Ethernet" : "Wi-Fi"
        case "bluetooth": return "Bluetooth"
        case "keepAwake": return "Keep Awake"
        case "microphone": return "Microphone"
        case "speaker": return "Speaker"
        case "notifications": return "Alerts"
        case "nightLight": return "Night Light"
        case "gameMode": return "Game Mode"
        case "darkMode": return "Colour Mode"
        case "screenSnip": return "Screen Snip"
        case "powerProfile": return "Power Profile"
        case "l2d": return "Live2D"
        }
        return ""
    }

    function tileOn(id) {
        switch (id) {
        case "network": return toggles.networkOn
        case "bluetooth": return toggles.bluetoothOn
        case "keepAwake": return toggles.keepAwakeOn
        case "microphone": return toggles.microphoneOn
        case "speaker": return toggles.speakerOn
        case "notifications": return toggles.notificationsOn
        case "nightLight": return toggles.nightLightOn
        case "gameMode": return toggles.gameModeOn
        case "darkMode": return toggles.darkModeOn
        case "powerProfile": return toggles.powerProfileName === "performance"
        case "l2d": return toggles.l2dOn
        }
        return false
    }

    function tileSubtitle(id) {
        switch (id) {
        case "network": return toggles.networkDetail
        case "bluetooth": return toggles.bluetoothDetail
        case "keepAwake": return toggles.keepAwakeOn ? "ON" : "OFF"
        case "microphone": return toggles.microphoneOn ? "ON" : "Muted"
        case "speaker": return toggles.speakerOn ? "ON" : "Muted"
        case "notifications": return toggles.notificationsOn ? "ON" : "Muted"
        case "nightLight": return toggles.nightLightOn ? toggles.nightLightTemperature + "K"
                                                    : (toggles.nightLightAuto ? "AUTO" : "OFF")
        case "gameMode": return toggles.gameModeOn ? "ON" : "OFF"
        case "darkMode": return toggles.darkModeName === "light" ? "Light" : (toggles.darkModeName === "auto" ? "Auto" : "Dark")
        case "screenSnip": return "Tap"
        case "powerProfile": return toggles.powerProfileName === "saver" ? "Saver" : (toggles.powerProfileName === "performance" ? "Performance" : "Balanced")
        case "l2d": return toggles.l2dOn ? toggles.l2dDetail : "OFF"
        }
        return ""
    }

    function tileIcon(id) {
        switch (id) {
        case "network":
            return toggles.networkKind === "ethernet" ? "settings_ethernet"
                                                      : (toggles.networkOn ? "wifi" : "wifi_off")
        case "bluetooth": return !toggles.bluetoothOn ? "bluetooth_disabled"
                                                      : (toggles.bluetoothConnected ? "bluetooth_connected" : "bluetooth")
        case "keepAwake": return "emoji_food_beverage"
        case "microphone": return toggles.microphoneOn ? "mic" : "mic_off"
        case "speaker": return toggles.speakerOn ? "volume_up" : "volume_off"
        case "notifications": return toggles.notificationsOn ? "notifications_active" : "notifications_off"
        case "nightLight": return "bedtime"
        case "gameMode": return "gamepad"
        case "darkMode": return toggles.darkModeName === "light" ? "light_mode" : (toggles.darkModeName === "auto" ? "brightness_auto" : "dark_mode")
        case "screenSnip": return "screenshot_region"
        case "powerProfile": return toggles.powerProfileName === "saver" ? "energy_savings_leaf" : (toggles.powerProfileName === "performance" ? "speed" : "balance")
        case "l2d": return "animation"
        }
        return ""
    }

    // Solid glyph while ON, for the ones whose icon has no state of its own.
    function tileFilled(id) {
        return (id === "nightLight" || id === "gameMode") && toggles.tileOn(id)
    }

    function tileClicked(id) {
        switch (id) {
        case "network": toggles.networkToggled(); break
        case "bluetooth": toggles.bluetoothToggled(); break
        case "keepAwake": toggles.keepAwakeToggled(); break
        case "microphone": toggles.microphoneToggled(); break
        case "speaker": toggles.speakerToggled(); break
        case "notifications": toggles.notificationsToggled(); break
        case "nightLight": toggles.nightLightToggled(); break
        case "gameMode": toggles.gameModeToggled(); break
        case "darkMode": toggles.darkModeToggled(); break
        case "powerProfile": toggles.powerProfileCycled(); break
        case "l2d": toggles.l2dToggled(); break
        case "screenSnip":
            toggles.panelCloseRequested()
            toggles.tileActionRequested(id)
            break
        }
    }

    function tileRightClicked(id) {
        if (id === "network" && toggles.networkKind !== "ethernet")
            toggles.openDialogRequested("network")
        else if (id === "bluetooth")
            toggles.openDialogRequested("bluetooth")
        else if (id === "nightLight")
            toggles.openDialogRequested("nightLight")
        else if (id === "microphone" || id === "speaker")
            toggles.openDialogRequested(id)
    }

    Rectangle {
        x: 40
        y: 362
        width: 575
        height: 275 + toggles.tileExtra
        radius: 40
        color: toggles.wallOn ? Qt.alpha(toggles.placeholderGrey, toggles.cardAlpha) : toggles.placeholderGrey
        antialiasing: true
    }

    // One slot per catalog button, always present.
    Repeater {
        model: QT.catalog

        delegate: Item {
            id: tile

            required property string modelData

            readonly property int pos: {
                const t = toggles.tiles
                for (let i = 0; i < t.length; i++) {
                    if (t[i].id === tile.modelData)
                        return i
                }
                return -1
            }
            readonly property bool placed: pos >= 0
            readonly property var slot: pos >= 0 ? toggles.tileLayout.slots[pos] : undefined

            property string sizeName: "small"
            readonly property bool big: sizeName !== "small"
            property real slotW: 74
            property real slotX: 67
            property real slotY: 373

            Binding {
                target: tile
                property: "sizeName"
                value: tile.placed ? toggles.tiles[tile.pos].size : "small"
                when: tile.placed
            }
            Binding {
                target: tile
                property: "slotW"
                value: tile.slot ? tile.slot.w : 74
                when: tile.placed && tile.slot !== undefined
            }
            Binding {
                target: tile
                property: "slotX"
                value: 67 + (tile.slot ? tile.slot.x : 0)
                when: tile.placed && tile.slot !== undefined
            }
            Binding {
                target: tile
                property: "slotY"
                value: 373 + (tile.slot ? tile.slot.y + tile.slot.oy : 0)
                when: tile.placed && tile.slot !== undefined
            }

            property bool dragging: false
            property real dragX: 0
            property real dragY: 0

            x: dragging ? dragX : slotX
            y: dragging ? dragY : slotY
            z: dragging ? 20 : 0
            readonly property bool sliderMode: QT.isSlider(modelData) && big
            width: sliderMode ? slider.implicitWidth + 5 : toggle.implicitWidth
            height: sliderMode ? slider.implicitHeight : toggle.implicitHeight

            opacity: placed ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
            Behavior on slotW {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on x {
                enabled: !tile.dragging
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: !tile.dragging
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }

            VolumeSlider {
                id: slider
                flatShadow: toggles.mt.quickFlat
                visible: tile.sliderMode
                sliderWidth: tile.slotW
                enabled: !toggles.editing
                label: toggles.tileName(tile.modelData)
                icon: toggles.tileIcon(tile.modelData)
                muted: !toggles.tileOn(tile.modelData)
                value: tile.modelData === "microphone" ? toggles.microphoneVolume : toggles.speakerVolume
                onIconClicked: toggles.tileClicked(tile.modelData)
                onMoved: value => {
                    if (tile.modelData === "microphone")
                        toggles.microphoneVolumeMoved(value)
                    else
                        toggles.speakerVolumeMoved(value)
                }
                onRightClicked: toggles.tileRightClicked(tile.modelData)
            }

            QuickToggle {
                flatShadow: toggles.mt.quickFlat
                id: toggle
                visible: !tile.sliderMode
                kind: (tile.big || (toggles.tileColumns <= 2 && tile.slotW >= 140)) ? "wide" : "round"
                wideWidth: tile.slotW
                roundWidth: tile.slotW
                enabled: !toggles.editing
                on: toggles.tileOn(tile.modelData)
                label: toggles.tileName(tile.modelData)
                subtitle: toggles.tileSubtitle(tile.modelData)
                icon: toggles.tileIcon(tile.modelData)
                iconFilled: toggles.tileFilled(tile.modelData)
                onClicked: toggles.tileClicked(tile.modelData)
                onRightClicked: toggles.tileRightClicked(tile.modelData)
            }

            MouseArea {
                id: editArea
                anchors.fill: parent
                visible: toggles.editing && tile.placed
                enabled: visible
                hoverEnabled: true
                cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property real grabX: 0
                property real grabY: 0

                function endDrag() {
                    if (!tile.dragging)
                        return
                    tile.dragging = false
                    const to = toggles.dropIndex
                    toggles.dropIndex = -1
                    if (to >= 0 && to !== tile.pos)
                        toggles.tileMoveRequested(tile.pos, to)
                }

                onPressed: mouse => {
                    grabX = mouse.x
                    grabY = mouse.y
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return
                    if (!tile.dragging && Math.abs(mouse.x - grabX) + Math.abs(mouse.y - grabY) < 8)
                        return
                    const p = mapToItem(toggles, mouse.x, mouse.y)
                    tile.dragging = true
                    tile.dragX = p.x - grabX
                    tile.dragY = p.y - grabY
                    toggles.dropIndex = toggles.tileSlotNear(p.x, p.y)
                }
                onReleased: endDrag()
                onCanceled: endDrag()
            }

            Rectangle {
                id: removeBadge
                visible: toggles.editing && tile.placed && !tile.dragging
                x: -7
                y: -7
                width: 24
                height: 24
                radius: width / 2
                color: toggles.mt.pLine
                antialiasing: true

                MaterialIcon {
                    name: "remove"
                    size: 16
                    fill: 1
                    color: "white"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toggles.tileRemoveRequested(tile.pos)
                }
            }

            Rectangle {
                id: resizeBadge
                visible: toggles.editing && tile.placed && !tile.dragging
                x: tile.slotW - width + 7
                y: -7
                width: 24
                height: 24
                radius: width / 2
                color: toggles.mt.pLine
                opacity: toggles.canResize(tile.pos) ? 1 : 0.35
                antialiasing: true

                MaterialIcon {
                    name: toggles.resizeGrows(tile.pos) ? "open_in_full" : "close_fullscreen"
                    size: 14
                    fill: 1
                    color: "white"
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    enabled: toggles.canResize(tile.pos)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toggles.tileResizeRequested(tile.pos)
                }
            }
        }
    }

    // Where a dragged button would land: an outline around that slot.
    Rectangle {
        readonly property bool shown: toggles.editing && toggles.dropIndex >= 0 && toggles.dropIndex < toggles.tiles.length
        readonly property var dropSlot: shown ? toggles.tileLayout.slots[toggles.dropIndex] : null
        visible: shown
        x: 67 + (dropSlot ? dropSlot.x : 0) - 5
        y: 373 + (dropSlot ? dropSlot.y : 0) - 4
        width: (dropSlot ? dropSlot.w : 0) + 10
        height: (dropSlot ? dropSlot.rowH : 75) + 8
        radius: 44
        color: "transparent"
        border.width: 3
        border.color: toggles.mt.accentCyan
        antialiasing: true
    }

    // Brightness: one slider per controllable monitor (BrightnessSlider.qml).
    Column {
        x: 67
        y: 570 + toggles.tileExtra
        width: 514
        spacing: 4

        Repeater {
            model: toggles.brightnessMonitors
            BrightnessSlider {
                required property var modelData
                readonly property bool many: toggles.brightnessMonitors.length > 1
                sliderWidth: 514
                compact: many
                label: many ? modelData.name : ""
                brightness: modelData.percent
                onBrightnessMoved: value => toggles.brightnessMonitorMoved(modelData.name, value)
            }
        }
    }

    // Room the multi-monitor rows need beyond what the single 56px slider reserved.
    readonly property real brightnessExtra: {
        const n = brightnessMonitors.length
        if (n <= 1)
            return 0
        return Math.max(0, n * 36 + (n - 1) * 4 - 56)
    }
}
