import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services
import "../quickPanel/QuickPanelMath.js" as QPM
import qs.modules.mizu.phone

// Lazily loaded visual stage for LauncherPhone: holds catcher, win, clock,
// enter/exit animations, focus timer, PhoneBody, and LauncherFace.
Scope {
    id: stageRoot

    required property var controller

    readonly property alias faceItem: face
    readonly property bool windowVisible: win.visible

    property real lift: 100000
    property real tilt: 1
    property real exitPeak: 0
    property real exitPeakMs: 130
    property real exitDrop: 0

    readonly property bool animating: enterAnim.running || exitAnim.running || exitDelay.running

    Component.onCompleted: controller.attachStage(stageRoot)
    Component.onDestruction: controller.detachStage(stageRoot)

    function dropDistance() {
        return Math.ceil(win.shownHeight) + 2
    }

    function applyText(text) {
        face.setText(text)
        face.focusSearch()
    }

    function handleOpenChanged() {
        if (controller.open) {
            if (controller.quickPanel && (controller.quickPanel.open || controller.quickPanel.settingsOpen))
                controller.quickPanel.close()
            exitDelay.stop()
            exitAnim.stop()
            if (controller.source)
                controller.source.sync()
            face.reset()
            controller.shown = true
            const hidden = dropDistance()
            if (stageRoot.lift > hidden)
                stageRoot.lift = hidden
            enterAnim.restart()
            focusTimer.restart()
        } else {
            enterAnim.stop()
            const rising = stageRoot.lift > 20
            stageRoot.exitPeak = rising ? stageRoot.lift : -controller.bounce * 0.7
            stageRoot.exitPeakMs = rising ? 1 : 130
            stageRoot.exitDrop = dropDistance()
            if (phone.crisp)
                exitDelay.restart()
            else
                exitAnim.restart()
        }
    }

    // ===== the pull-out =====
    ParallelAnimation {
        id: enterAnim

        SequentialAnimation {
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: -stageRoot.controller.bounce
                duration: 340
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: 0
                duration: 170
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: -stageRoot.controller.bounce * 0.14
                duration: 110
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: 0
                duration: 110
                easing.type: Easing.InQuad
            }
        }

        NumberAnimation {
            target: stageRoot
            property: "tilt"
            to: 0
            duration: 820
            easing.type: Easing.OutElastic
            easing.amplitude: 1
            easing.period: 0.4
        }
    }

    Timer {
        id: exitDelay
        interval: 40
        onTriggered: {
            if (!stageRoot.controller.open)
                exitAnim.restart()
        }
    }

    ParallelAnimation {
        id: exitAnim

        onFinished: {
            stageRoot.controller.shown = false
            stageRoot.lift = 100000
            stageRoot.tilt = 1
        }

        SequentialAnimation {
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: stageRoot.exitPeak
                duration: stageRoot.exitPeakMs
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: stageRoot
                property: "lift"
                to: stageRoot.exitDrop
                duration: 340
                easing.type: Easing.InCubic
            }
        }

        NumberAnimation {
            target: stageRoot
            property: "tilt"
            to: 1
            duration: 440
            easing.type: Easing.InQuad
        }
    }

    Timer {
        id: focusTimer
        interval: 140
        onTriggered: {
            if (stageRoot.controller.open)
                face.focusSearch()
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: win.visible
    }

    // ===== click away =====
    PanelWindow {
        id: catcher

        screen: stageRoot.controller.targetScreen
        visible: stageRoot.controller.open && win.visible
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "mizu-launcher-clickaway"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: stageRoot.controller.close()
        }
    }

    // ===== the window =====
    PanelWindow {
        id: win

        screen: stageRoot.controller.targetScreen
        visible: stageRoot.controller.shown
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "mizu-launcherphone"
        WlrLayershell.keyboardFocus: stageRoot.controller.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors {
            left: true
            bottom: true
        }

        readonly property real bleed: Math.max(24, Math.ceil(shownHeight * 0.04))
        margins.bottom: -Math.ceil(bleed)

        mask: Region {
            item: hitRect
        }

        readonly property real uiScale: ShellScale.forScreen(stageRoot.controller.targetScreen)
        readonly property real pixelRatio: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.devicePixelRatio : 1
        readonly property real monitorW: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.width : 1920
        readonly property real monitorH: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.height : 1080

        readonly property real gapPx: Math.round(stageRoot.controller.cornerGap * uiScale)
        readonly property real edgeMarginPx: stageRoot.controller.edgeMargin * uiScale

        readonly property real fit: {
            const room = monitorH - stageRoot.controller.barHeight - 4 - stageRoot.controller.edgeMargin - stageRoot.controller.headroom
            const natural = Math.max(0.3, Math.min(stageRoot.controller.maxScale, room / phone.implicitHeight))
            const tall = phone.swing.top + phone.implicitHeight
            const cap = (monitorH - (stageRoot.controller.barHeight + stageRoot.controller.headroom) * uiScale) / Math.max(1, tall)
            return Math.max(0.3, Math.min(natural * uiScale, Math.max(natural, cap)))
        }

        readonly property real shownHeight: phone.implicitHeight * fit * Math.min(1, Math.max(0.2, stageRoot.controller.peek))
        readonly property real fullBody: phone.implicitHeight * fit + edgeMarginPx
        readonly property real px0: gapPx + (phone.swing.left + phone.screenCenterX) * fit
        readonly property real pu0: shownHeight - phone.screenCenterY * fit

        readonly property real topU: Math.min(monitorH, Math.ceil(fullBody + phone.swing.top * fit
                                                                  + stageRoot.controller.headroom * uiScale))
        readonly property real winW: Math.min(monitorW, Math.ceil(
            px0 + (phone.implicitWidth + phone.swing.right - phone.screenCenterX) * fit + 4))

        implicitWidth: winW
        implicitHeight: topU + Math.ceil(bleed)

        readonly property real pivotXRaw: px0
        readonly property real pivotYRaw: topU - pu0 + stageRoot.lift

        function faceCutoffAt(x) {
            return QPM.faceCutoffAt(phone.faceWidth, phone.faceHeight, phone.thickness,
                                    phone.yaw, phone.pitch, phone.roll,
                                    0, 0, 0, phone.perspective, phone.pose,
                                    shownHeight, fit, x, 0, 0)
        }
        readonly property real faceVisibleBottom: Math.min(faceCutoffAt(0), faceCutoffAt(phone.faceWidth))

        readonly property bool settled: stageRoot.controller.open && stageRoot.lift === 0 && stageRoot.tilt === 0 && !stageRoot.animating
        readonly property real gridPx: Math.max(1, pixelRatio)
        readonly property real sceneX: pivotXRaw - phone.screenCenterX * fit - (phone.layerSwing.left + 8) * fit
        readonly property real sceneY: pivotYRaw - phone.screenCenterY * fit - (phone.layerSwing.top + 8) * fit

        readonly property real snapX: settled ? Math.round(sceneX * gridPx) / gridPx - sceneX : 0
        readonly property real snapY: settled ? Math.round(sceneY * gridPx) / gridPx - sceneY : 0

        Item {
            id: hitRect

            readonly property real topY: win.topU - win.shownHeight

            x: win.px0 - phone.screenCenterX * win.fit
            y: topY
            width: stageRoot.controller.open ? phone.implicitWidth * win.fit : 0
            height: stageRoot.controller.open ? Math.max(0, win.topU + Math.ceil(win.bleed) - topY) : 0
        }

        Item {
            id: pivot

            x: win.pivotXRaw + win.snapX
            y: win.pivotYRaw + win.snapY

            PhoneBody {
                id: phone

                x: -phone.screenCenterX * win.fit
                y: -phone.screenCenterY * win.fit
                transformOrigin: Item.TopLeft
                scale: win.fit

                windowShown: win.visible
                moving: stageRoot.animating || !win.visible

                rollOffset: stageRoot.tilt * stageRoot.controller.tiltRoll
                pitchOffset: stageRoot.tilt * stageRoot.controller.tiltPitch
                yawOffset: stageRoot.tilt * stageRoot.controller.tiltYaw
                swingRoll: stageRoot.controller.tiltRoll
                swingPitch: stageRoot.controller.tiltPitch
                swingYaw: stageRoot.controller.tiltYaw

                renderScale: win.fit * win.pixelRatio

                LauncherFace {
                    id: face

                    source: stageRoot.controller.source
                    renderScale: phone.renderScale
                    visibleBottom: win.faceVisibleBottom
                    clockText: Qt.formatDateTime(clock.date, SettingsService.flag("time.use24h") ? "HH:mm" : "hh:mmAP")
                    dateText: Qt.formatDate(clock.date, "ddd, d  MMM")

                    onAppActivated: app => {
                        stageRoot.controller.close()
                        stageRoot.controller.source.launch(app)
                    }
                    onCloseRequested: stageRoot.controller.close()
                }
            }
        }
    }
}
