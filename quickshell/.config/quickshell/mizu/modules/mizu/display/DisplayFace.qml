import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.launcher
import qs.modules.mizu.phone

// The screen of the display phone (DisplayPhone.qml): the screen selector, Windows+P style. Same 654x1214 frame as
// the launcher's face, so it sits in the same PhoneBody, with the same header (clock + date, the wallpaper as an LCD).
//
//   - four leaning keys, one per mode of niri-display-mode: PC screen only, Extend, Duplicate, Second screen only
//   - a chip at the top right says which screens are connected right now
//   - Extend, Duplicate and Second screen only need a second screen: with only one connected they are dimmed
//
// Keys: 1-4 pick a mode, Up / Down move the pick, Enter runs it, Escape closes (closeRequested).
//
// Picking a mode runs `niri-display-mode <mode>` (niri/.config/niri/scripts) and asks the phone to go away
// (modeChosen). Pure UI apart from that one command.
Item {
    id: face

    // This monitor's theme: Theme.of() gives the shell's own unless the monitor has one.
    readonly property var mt: Theme.of(QsWindow.window)

    // Keeps the classic (white) look in the first dark mode, like the other phone screens (Theme.classicFor).
    readonly property bool classicPanel: true

    width: 654
    height: 1214

    // ===== what it is given =====
    property string clockText: "00:00AM"
    property string dateText: "Sun, 20  Sep"
    property real renderScale: 1
    // How far down the face (design units) is above the monitor's bottom edge: the keys are laid out above it.
    property real visibleBottom: 1214
    // The monitor the phone is up on: its wallpaper is the one drawn behind the keys.
    property string screenName: ""

    // ===== what it asks for =====
    signal modeChosen(string mode)
    signal closeRequested()

    // ===== the modes =====
    readonly property var modes: [
        { mode: "pc", icon: "laptop", label: "PC screen only", subtitle: "Just this laptop's panel", needsExternal: false },
        { mode: "extend", icon: "desktop_windows", label: "Extend", subtitle: "One desktop across both screens", needsExternal: true },
        { mode: "mirror", icon: "content_copy", label: "Duplicate", subtitle: "Same picture on both screens", needsExternal: true },
        { mode: "second", icon: "tv", label: "Second screen only", subtitle: "Switch the laptop's panel off", needsExternal: true }
    ]

    readonly property int screenCount: Quickshell.screens.length
    readonly property bool hasExternal: screenCount > 1

    // ===== the layout (design units) =====
    readonly property real sideX: 52
    readonly property real keyW: 550
    readonly property real topY: 140
    readonly property real keyGap: 22
    readonly property real keyH: Math.max(96, Math.min(140, (face.visibleBottom - face.topY - 44 - 3 * face.keyGap) / 4))

    // ===== state =====
    property int pick: 0

    function available(index) {
        return !face.modes[index].needsExternal || face.hasExternal
    }

    function run(index) {
        if (index < 0 || index >= face.modes.length || !face.available(index))
            return
        const mode = face.modes[index].mode
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/niri/scripts/niri-display-mode", mode])
        face.modeChosen(mode)
    }

    function reset() {
        face.pick = 0
    }

    function focusKeys() {
        keys.forceActiveFocus()
    }

    // ===== the wallpaper, as an LCD (the launcher's, LauncherLcd.qml) =====
    readonly property string lcdPath: PanelImages.phoneWallpaperFor(face.screenName)
    readonly property bool lcdOn: face.lcdPath !== ""

    LauncherLcd {
        id: lcdLayer

        z: -10
        x: mt.phoneScreenInset
        y: mt.phoneScreenInset
        width: face.width - 2 * mt.phoneScreenInset
        height: face.height - 2 * mt.phoneScreenInset
        path: face.lcdPath
        framing: PanelImages.phoneMode === "picture" ? PanelImages.framingFor("phone") : null
        renderScale: face.renderScale
        active: face.visible
    }

    readonly property color inkLeft: face.lcdOn && lcdLayer.sampled
        ? (lcdLayer.darkLeft ? mt.onPicture : mt.colBorder) : mt.pInk
    readonly property color inkRight: face.lcdOn && lcdLayer.sampled
        ? (lcdLayer.darkRight ? mt.onPicture : mt.colBorder) : mt.pInk

    // ===== top strip: clock + date, and the screens that are connected =====
    Column {
        x: 67
        y: 36
        spacing: -7

        Text {
            text: face.clockText
            color: face.inkLeft
            font.family: mt.fontFamily
            font.pixelSize: 24
            font.weight: Font.ExtraBold
            font.styleName: mt.fontStyleBold
        }

        Text {
            text: face.dateText
            color: face.inkLeft
            font.family: mt.fontFamily
            font.pixelSize: 20
        }
    }

    Row {
        x: 654 - 67 - width
        y: 38
        spacing: 6

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "monitor"
            size: 22
            weight: 600
            color: face.inkRight
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: face.screenCount === 1 ? "1 screen" : face.screenCount + " screens"
            color: face.inkRight
            font.family: mt.fontFamily
            font.pixelSize: 20
            font.weight: Font.ExtraBold
            font.styleName: mt.fontStyleBold
        }
    }

    // ===== title =====
    Text {
        x: face.sideX
        y: 92
        text: "Display"
        color: face.inkLeft
        font.family: mt.fontFamily
        font.pixelSize: 34
        font.weight: Font.ExtraBold
        font.styleName: mt.fontStyleBold
    }

    // ===== the keys =====
    FocusScope {
        id: keys

        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
                face.pick = event.key - Qt.Key_1
                face.run(face.pick)
            } else if (event.key === Qt.Key_Up) {
                face.pick = (face.pick + face.modes.length - 1) % face.modes.length
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                face.pick = (face.pick + 1) % face.modes.length
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                face.run(face.pick)
            } else if (event.key === Qt.Key_Escape) {
                face.closeRequested()
            } else {
                return
            }
            event.accepted = true
        }

        Repeater {
            model: face.modes

            delegate: Item {
                id: tile

                required property int index
                required property var modelData

                readonly property bool usable: face.available(index)
                readonly property bool picked: face.pick === index
                readonly property bool hovered: area.containsMouse && usable
                readonly property color accent: mt.attributeColors[index % mt.attributeColors.length]

                x: face.sideX
                y: face.topY + index * (face.keyH + face.keyGap)
                width: face.keyW + 9
                height: face.keyH + 7
                opacity: usable ? 1 : 0.4

                LeanKey {
                    id: key

                    capW: face.keyW
                    capH: face.keyH
                    skew: 0.08 * mt.settingsLean
                    radius: 36
                    lit: tile.hovered || tile.picked && tile.usable
                    hovered: tile.hovered
                    pressed: area.pressed && tile.usable
                    flatShadow: mt.quickFlat
                    borderBase: 4
                    borderLit: 4.5
                    ringExtra: 7
                    shadowBaseX: 6
                    shadowBaseY: 5

                    readonly property color ink: Qt.tint(mt.pInk, Qt.rgba(mt.colBorder.r, mt.colBorder.g, mt.colBorder.b, litP))

                    // the big faint number
                    Text {
                        x: key.capW - implicitWidth - 44
                        y: 12
                        text: "0" + (tile.index + 1)
                        color: Qt.rgba(key.ink.r, key.ink.g, key.ink.b, 0.14)
                        font.family: mt.fontFamily
                        font.pixelSize: 64
                        font.weight: Font.ExtraBold
                        font.styleName: mt.fontStyleBold
                    }

                    // the diamond with the icon
                    Rectangle {
                        x: 80 - width / 2
                        y: key.capH / 2 - height / 2
                        width: 62
                        height: 62
                        radius: 17
                        rotation: 45
                        color: tile.accent
                        border.width: 4
                        border.color: key.litP > 0.5 ? mt.colBorder : mt.pLine
                        antialiasing: true
                    }

                    MaterialIcon {
                        x: 80 - width / 2
                        y: key.capH / 2 - height / 2
                        size: 38
                        name: tile.modelData.icon
                        weight: mt.settingsIconWeight
                        color: mt.colBorder
                    }

                    Text {
                        x: 146
                        y: key.capH / 2 - 34
                        width: key.capW - 146 - 60
                        elide: Text.ElideRight
                        text: tile.modelData.label
                        color: key.ink
                        font.family: mt.fontFamily
                        font.pixelSize: 33
                        font.weight: Font.ExtraBold
                        font.styleName: mt.fontStyleBold
                    }

                    Text {
                        x: 146
                        y: key.capH / 2 + 12
                        width: key.capW - 146 - 60
                        elide: Text.ElideRight
                        text: !tile.usable ? "Connect a second screen first" : tile.modelData.subtitle
                        color: key.litP > 0.5 ? Qt.rgba(mt.colBorder.r, mt.colBorder.g, mt.colBorder.b, 0.78) : mt.pInkSub
                        font.family: mt.fontFamily
                        font.pixelSize: 19
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: area

                    width: face.keyW
                    height: face.keyH
                    hoverEnabled: true
                    cursorShape: tile.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onEntered: face.pick = tile.index
                    onClicked: face.run(tile.index)
                }
            }
        }
    }
}
