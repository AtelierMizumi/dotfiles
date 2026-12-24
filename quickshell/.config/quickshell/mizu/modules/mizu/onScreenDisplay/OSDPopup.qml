import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services
import qs.modules.common.widgets

// The volume, microphone and brightness bar. It stands at the right edge, halfway up, on the monitor that was focused when
// OSDSource.show() was called, and goes by itself (OSDSource's timer) or as soon as the pointer touches it.
//
// One window per screen, made once: `revealed` is each one's own fade, so hiding is a fade and not a window that is gone.
Variants {
    id: root

    readonly property int gap: 20

    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData
        screen: modelData

        readonly property bool isTarget: modelData.name === OSDSource.targetMonitorName
        readonly property bool wantsShow: win.isTarget && OSDSource.open

        // 0 fully hidden .. 1 fully shown. Starts at 0 so a screen that
        // isn't the target right now (the common case — only one screen
        // is ever the target) never pops visible at all.
        property real revealed: 0

        onWantsShowChanged: {
            showAnim.stop()
            hideAnim.stop()
            if (wantsShow)
                showAnim.restart()
            else
                hideAnim.restart()
        }

        NumberAnimation {
            id: showAnim
            target: win
            property: "revealed"
            to: 1
            duration: 160
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: hideAnim
            target: win
            property: "revealed"
            to: 0
            duration: 220
            easing.type: Easing.InCubic
        }

        visible: revealed > 0.001
        color: "transparent"
        // Doesn't reserve screen space, like the Quick Panel.
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "mizu-osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        BackgroundEffect.blurRegion: win.revealed > 0.001 ? indicator.glass.blurRegion : null

        readonly property real uiScale: ShellScale.forScreen(win.screen)
        readonly property real edge: BarPositionService.position === "right" ? BarPositionService.thickness : 0

        // Held by one edge only, the compositor centres it along that edge.
        anchors.right: true
        margins.right: Math.round((win.edge + root.gap) * win.uiScale)

        implicitWidth: Math.ceil(indicator.width * win.uiScale)
        implicitHeight: Math.ceil(indicator.height * win.uiScale)

        // Only takes the mouse while actually shown — a hidden window
        // with revealed: 0 is invisible anyway, but this keeps a
        // mid-fade window from eating hover events past its own fade.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: win.revealed > 0.001
            onEntered: OSDSource.hide()
        }

        ScaleHost {
            anchors.fill: parent
            factor: win.uiScale

            OSDIndicator {
                id: indicator
                kind: OSDSource.kind
                value: OSDSource.kind === "mic" ? OSDSource.micVolume
                    : OSDSource.kind === "brightness" ? OSDSource.brightness
                    : OSDSource.speakerVolume
                muted: OSDSource.kind === "mic" ? OSDSource.micMuted : OSDSource.speakerMuted

                opacity: win.revealed
                glass.unit: win.uiScale
            }
        }
    }
}
