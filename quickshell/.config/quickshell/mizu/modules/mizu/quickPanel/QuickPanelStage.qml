import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.services
import "../../common/functions/PhoneMath.js" as PM
import "../../common/functions/FlipMath.js" as FM
import "PhoneRoute.js" as PR
import "QuickPanelMath.js" as QPM
import qs.modules.common
import qs.modules.mizu.launcher
import qs.modules.mizu.phone
import qs.modules.mizu.settings

// Lazily loaded visual stage for QuickPanel: holds the PanelWindows (catcher + win),
// SystemClock, FrameAnimation, all entrance/exit/buzz/flip/route animations, PhoneBody,
// QuickPanelFace, LauncherFace, PowerMenu rail, alert touch handlers, and SettingsStage.
Scope {
    id: stageRoot

    required property var controller

    property int flipMs: 200
    readonly property var flipCurve: [0.30, 0.0, 0.20, 1.0, 1.0, 1.0]
    property int flipPrepFrames: 2
    property int flipPrepMaxMs: 260
    property int launchInMs: 340
    property int launchTiltMs: 460
    property int launchOutMs: 300
    readonly property var launchCurve: [0.32, 0.72, 0, 1, 1, 1]
    readonly property var launchOutCurve: [0.5, 0, 0.7, 0.35, 1, 1]
    readonly property real enterSpeed: 1
    property real flipDip: 0.12
    property real flipWobble: 2.5
    property int flipRingMs: 380
    property bool ringKeepsLite: true
    property real ringSign: 1

    property real barHeight: 63
    property real edgeMargin: 10
    property real maxScale: 1
    property real bounce: 34
    property real headroom: 44
    property real railGap: controller.flat2d ? 26 : 60
    property real tiltRoll: controller.flat2d ? 0 : 12
    property real tiltPitch: controller.flat2d ? 0 : 10
    property real tiltYaw: controller.flat2d ? 0 : -6
    property real alertMargin: 26

    property real buzzAmount: SettingsService.flag("notify.buzz") ? 9 : 0
    property real buzzHz: 15
    property int buzzPulses: 2
    property int buzzBurstMs: 340
    property int buzzGapMs: 130
    property int buzzRiseMs: 700

    property int routeMs: 200
    readonly property var routeCurve: [0.40, 0.0, 0.20, 1.0, 1.0, 1.0]

    readonly property bool windowVisible: win.visible
    readonly property bool settingsShown: sstage.shownOpacity > 0.001
    readonly property bool routing: routePrep.running || routeAnim.running
    readonly property bool powerMenuOpen: panelFace.powerMenuOpen
    readonly property bool networkDialogOpen: panelFace.networkDialogOpen
    readonly property bool bluetoothDialogOpen: panelFace.bluetoothDialogOpen
    readonly property bool nightLightDialogOpen: panelFace.nightLightDialogOpen
    readonly property string audioDialogKind: panelFace.audioDialogKind
    readonly property bool anyQuickDialogOpen: panelFace.powerMenuOpen
        || panelFace.networkDialogOpen || panelFace.bluetoothDialogOpen
        || panelFace.nightLightDialogOpen || panelFace.audioDialogKind !== ""

    Component.onCompleted: {
        if (controller.settingsOpen && !controller.open) {
            stage.flip = 1
            stage.sPop = 0
            stage.sTilt = 1
            stage.sAlpha = 0
        }
        controller.attachStage(stageRoot)
    }
    Component.onDestruction: controller.detachStage(stageRoot)

    function stopRing() {
        ring.stop()
        stage.wob = 0
    }

    function turnTo(p) {
        stopRing()
        flipAnim.stop()
        flipAnim.to = p
        armPrep(flipPrep)
    }

    function armPrep(timer) {
        prepFrames.count = 0
        prepSince = Date.now()
        timer.restart()
    }

    function prepReady() {
        return prepFrames.count >= stageRoot.flipPrepFrames || Date.now() - prepSince >= stageRoot.flipPrepMaxMs
    }

    function prepareTurnFromStandaloneSettings() {
        backSettle.stop()
        settingsEnter.stop()
        settingsExit.stop()
        stage.sPop = 1
        stage.sAlpha = 1
        stage.sTilt = 0
        turnTo(0)
    }

    function prepareTurnFromQuick() {
        backSettle.stop()
        turnTo(0)
    }

    function resetFlipOnOtherMonitor() {
        settingsEnter.stop()
        settingsExit.stop()
        stage.flip = 0
    }

    function stopBackSettleAndRing() {
        backSettle.stop()
        stopRing()
    }

    function openSettingsFromQuick() {
        panelFace.powerMenuOpen = false
        panelFace.networkDialogOpen = false
        panelFace.bluetoothDialogOpen = false
        panelFace.nightLightDialogOpen = false
        panelFace.audioDialogKind = ""
        settingsExit.stop()
        stage.sPop = 1
        stage.sAlpha = 1
        stage.sTilt = 0
        turnTo(1)
    }

    function openStandaloneLandscape(wasCold) {
        settingsExit.stop()
        flipPrep.stop()
        flipAnim.stop()
        if (wasCold || !win.visible) {
            stage.sPop = 0
            stage.sTilt = 1
            stage.sAlpha = 0
        }
        stage.flip = 1
        settingsEnter.restart()
    }

    function closeSettingsVisual() {
        backSettle.stop()
        stopRing()
        flipPrep.stop()
        flipAnim.stop()
        if (stage.flip > 0.5) {
            stage.flip = 1
            settingsEnter.stop()
            settingsExit.restart()
        } else {
            stage.flip = 0
        }
    }

    function restartLandscapeFocus() {
        landscapeFocus.restart()
    }

    function restartFocusTimer() {
        focusTimer.restart()
    }

    function applyBuzz(wasUp) {
        buzzTimer.interval = wasUp ? 0 : stageRoot.buzzRiseMs
        buzzTimer.restart()
    }

    function closeQuickDialogs() {
        panelFace.closeDialogs()
    }

    function setPowerMenuOpen(on) {
        panelFace.powerMenuOpen = on
    }

    function resetAppsFace() {
        appsFace.reset()
    }

    function appendAppsText(seed) {
        appsFace.appendText(seed)
    }

    function setAppsText(seed) {
        appsFace.setText(seed)
    }

    function appsQuery() {
        return appsFace.query
    }

    function backAppsFace() {
        appsFace.back()
    }

    function movePowerRail(delta) {
        powerRail.move(delta)
    }

    function triggerCurrentPowerRail() {
        if (powerRail.currentIndex >= 0)
            powerRail.trigger(powerRail.currentIndex)
    }

    function quickKeyPressed(event) {
        if (!controller.open || controller.settingsShown)
            return
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        const alt = (event.modifiers & Qt.AltModifier) !== 0
        const meta = (event.modifiers & Qt.MetaModifier) !== 0
        if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
            controller.jump(event.key - Qt.Key_0)
            event.accepted = true
            return
        }
        if (controller.faceScreen === "apps") {
            if (event.key === Qt.Key_Escape) {
                appsFace.back()
                event.accepted = true
            } else if (PR.startsSearch(event.text, ctrl, alt, meta)) {
                appsFace.appendText(event.text)
                event.accepted = true
            }
            return
        }
        if (panelFace.powerMenuOpen) {
            if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                powerRail.move(-1)
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                powerRail.move(1)
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    || event.key === Qt.Key_Space) {
                triggerCurrentPowerRail()
                event.accepted = true
                return
            }
        }
        if (event.key === Qt.Key_Escape) {
            if (anyQuickDialogOpen)
                controller.closeQuickDialogs()
            else
                controller.back()
            event.accepted = true
        } else if (SettingsService.flag("panel.typeToSearch") && PR.startsSearch(event.text, ctrl, alt, meta)) {
            controller.goApps(event.text)
            event.accepted = true
        }
    }

    function goSettingsPage(name) {
        const f = sstage.face
        if (!f)
            return
        for (let i = 0; i < f.pages.length; i++) {
            if (f.pages[i].id === name)
                f.go(i)
        }
    }

    function scrollToLive2d() {
        if (sstage.face && sstage.face.scrollToCard)
            sstage.face.scrollToCard("desktop", "Live2D")
    }

    function stopRouteAnim() {
        routeAnim.stop()
        routePrep.stop()
    }

    function syncFace() {
        const want = controller.faceScreen === "apps" ? 1 : 0
        routeAnim.stop()
        routePrep.stop()
        if (!win.visible) {
            controller.routeK = want
            return
        }
        if (controller.routeK === want) {
            focusPhoneKeys()
            return
        }
        routeAnim.to = want
        armPrep(routePrep)
    }

    function focusPhoneKeys() {
        if (!controller.open || stageRoot.routing)
            return
        if (controller.settingsOpen || controller.turningBack)
            keys.forceActiveFocus()
        else if (controller.faceScreen === "apps")
            appsFace.focusSearch()
        else
            keys.forceActiveFocus()
    }

    function focusLandscape() {
        if (!controller.settingsOpen && !controller.turningBack)
            return
        keys.forceActiveFocus()
    }

    function applyUpEnter() {
        exitDelay.stop()
        exitAnim.stop()
        if (controller.skipEnter) {
            controller.skipEnter = false
            enterAnim.stop()
            stage.lift = 0
            stage.tilt = 0
            return
        }
        if (stage.lift > stage.enterFrom)
            stage.lift = stage.enterFrom
        enterAnim.restart()
    }

    function applyUpExit() {
        enterAnim.stop()
        panelFace.powerMenuOpen = false
        panelFace.networkDialogOpen = false
        panelFace.bluetoothDialogOpen = false
        panelFace.nightLightDialogOpen = false
        panelFace.audioDialogKind = ""
        if (stage.flip > 0.5) {
            stage.lift = stage.hiddenLift
            return
        }
        const rising = stage.lift > 20
        stage.exitPeak = rising ? stage.lift : -stageRoot.bounce * 0.7
        stage.exitPeakMs = rising ? 1 : 130
        if (phone.crisp && !controller.launching)
            exitDelay.restart()
        else
            exitAnim.restart()
    }

    // ===== waiting for the redraw before a move =====
    property real prepSince: 0
    FrameAnimation {
        id: prepFrames
        property int count: 0
        running: flipPrep.running || routePrep.running
        onTriggered: count++
    }

    Timer {
        id: focusTimer
        interval: stageRoot.controller.faceScreen === "apps" ? 20 : 140
        onTriggered: stageRoot.focusPhoneKeys()
    }

    Timer {
        id: landscapeFocus
        interval: 120
        onTriggered: stageRoot.focusLandscape()
    }

    Timer {
        id: routePrep
        interval: 16
        onTriggered: {
            if (!stageRoot.prepReady()) {
                routePrep.restart()
                return
            }
            routeAnim.restart()
        }
    }

    NumberAnimation {
        id: routeAnim
        target: stageRoot.controller
        property: "routeK"
        duration: stageRoot.routeMs
        easing.type: Easing.BezierSpline
        easing.bezierCurve: stageRoot.routeCurve
        onFinished: stageRoot.focusPhoneKeys()
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: win.visible
    }

    // ===== frame-time probe =====
    readonly property real perfLogMs: {
        const v = parseFloat(Quickshell.env("MIZU_PERF") ?? "")
        return isNaN(v) ? 0 : (v > 1 ? v : 22)
    }

    FrameAnimation {
        id: perfTick
        running: stageRoot.perfLogMs > 0 && win.visible
        property int total: 0
        property int slow: 0
        readonly property string phase: stage.flipping ? "turn"
            : enterAnim.running ? "enter"
            : exitAnim.running ? "exit"
            : ring.running ? "ring"
            : (settingsEnter.running || settingsExit.running) ? "pop"
            : "idle"

        onTriggered: {
            total++
            const ms = frameTime * 1000
            if (ms > stageRoot.perfLogMs) {
                slow++
                console.log("[perf] " + phase + ": " + ms.toFixed(1) + " ms frame")
            }
        }

        onRunningChanged: {
            if (!running && total > 0) {
                console.log("[perf] panel hidden: " + total + " frames, " + slow
                            + " over " + stageRoot.perfLogMs.toFixed(0) + " ms")
                total = 0
                slow = 0
            }
        }
    }

    Timer {
        id: exitDelay
        interval: 40
        onTriggered: {
            if (!stageRoot.controller.up)
                exitAnim.restart()
        }
    }

    Timer {
        id: buzzTimer
        onTriggered: buzzAnim.restart()
    }

    // ===== the animation =====
    ParallelAnimation {
        id: enterAnim

        SequentialAnimation {
            NumberAnimation {
                target: stage
                property: "lift"
                to: stageRoot.controller.launching ? 0 : -stageRoot.bounce
                duration: stageRoot.controller.launching ? stageRoot.launchInMs : 340
                easing.type: stageRoot.controller.launching ? Easing.BezierSpline : Easing.OutCubic
                easing.bezierCurve: stageRoot.launchCurve
            }
            NumberAnimation {
                target: stage
                property: "lift"
                to: 0
                duration: stageRoot.controller.launching ? 0 : 170
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                target: stage
                property: "lift"
                to: stageRoot.controller.launching ? 0 : -stageRoot.bounce * 0.14
                duration: stageRoot.controller.launching ? 0 : 110
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: stage
                property: "lift"
                to: 0
                duration: stageRoot.controller.launching ? 0 : 110
                easing.type: Easing.InQuad
            }
        }

        NumberAnimation {
            target: stage
            property: "tilt"
            to: 0
            duration: stageRoot.controller.launching ? stageRoot.launchTiltMs : 820
            easing.type: stageRoot.controller.launching ? Easing.BezierSpline : Easing.OutElastic
            easing.bezierCurve: stageRoot.launchCurve
            easing.amplitude: 1
            easing.period: 0.4
        }
    }

    ParallelAnimation {
        id: exitAnim

        SequentialAnimation {
            NumberAnimation {
                target: stage
                property: "lift"
                to: stageRoot.controller.launching ? stage.lift : stage.exitPeak
                duration: stageRoot.controller.launching ? 1 : stage.exitPeakMs
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: stage
                property: "lift"
                to: stage.hiddenLift
                duration: stageRoot.controller.launching ? stageRoot.launchOutMs : 340
                easing.type: stageRoot.controller.launching ? Easing.BezierSpline : Easing.InCubic
                easing.bezierCurve: stageRoot.launchOutCurve
            }
        }

        NumberAnimation {
            target: stage
            property: "tilt"
            to: 1
            duration: stageRoot.controller.launching ? stageRoot.launchOutMs : 440
            easing.type: stageRoot.controller.launching ? Easing.BezierSpline : Easing.InQuad
            easing.bezierCurve: stageRoot.launchOutCurve
        }
    }

    NumberAnimation {
        id: buzzAnim
        target: stage
        property: "buzzT"
        from: 0
        to: 1
        duration: stageRoot.buzzPulses * stageRoot.buzzBurstMs
            + Math.max(0, stageRoot.buzzPulses - 1) * stageRoot.buzzGapMs
        onFinished: stage.buzzT = 0
    }

    Timer {
        id: flipPrep
        interval: 16
        onTriggered: {
            if (!stageRoot.prepReady()) {
                flipPrep.restart()
                return
            }
            stageRoot.ringSign = flipAnim.to > 0.5 ? -1 : 1
            flipAnim.restart()
            ring.restart()
        }
    }

    SequentialAnimation {
        id: ring

        PauseAnimation {
            duration: Math.round(stageRoot.flipMs * 0.62 * stageRoot.enterSpeed)
        }
        NumberAnimation {
            target: stage
            property: "wob"
            to: stageRoot.ringSign * stageRoot.flipWobble
            duration: stageRoot.flipRingMs * 0.42 * stageRoot.enterSpeed
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: stage
            property: "wob"
            to: -stageRoot.ringSign * stageRoot.flipWobble * 0.1
            duration: stageRoot.flipRingMs * 0.38 * stageRoot.enterSpeed
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: stage
            property: "wob"
            to: 0
            duration: stageRoot.flipRingMs * 0.2 * stageRoot.enterSpeed
            easing.type: Easing.InOutSine
        }
    }

    NumberAnimation {
        id: flipAnim
        target: stage
        property: "flip"
        to: 1
        duration: Math.round(stageRoot.flipMs * stageRoot.enterSpeed)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: stageRoot.flipCurve
        onFinished: {
            if (!stageRoot.controller.settingsOpen)
                backSettle.restart()
        }
    }

    Timer {
        id: backSettle
        interval: 450
        onTriggered: {
            stageRoot.controller.turningBack = false
            stageRoot.focusPhoneKeys()
        }
    }

    ParallelAnimation {
        id: settingsEnter

        NumberAnimation {
            target: stage
            property: "sPop"
            to: 1
            duration: 560
            easing.type: Easing.OutBack
            easing.overshoot: 1.5
        }
        NumberAnimation {
            target: stage
            property: "sTilt"
            to: 0
            duration: 900
            easing.type: Easing.OutElastic
            easing.amplitude: 1
            easing.period: 0.45
        }
        NumberAnimation {
            target: stage
            property: "sAlpha"
            to: 1
            duration: 140
            easing.type: Easing.OutQuad
        }
    }

    ParallelAnimation {
        id: settingsExit

        onFinished: stage.flip = 0

        NumberAnimation {
            target: stage
            property: "sPop"
            to: 0
            duration: 340
            easing.type: Easing.InOutCubic
        }
        NumberAnimation {
            target: stage
            property: "sAlpha"
            to: 0
            duration: 290
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: stage
            property: "sTilt"
            to: 0.8
            duration: 340
            easing.type: Easing.InOutQuad
        }
    }

    // ===== click away =====
    PanelWindow {
        id: catcher

        screen: stageRoot.controller.targetScreen
        visible: stageRoot.controller.useCatcher && win.visible
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "mizu-quickpanel-clickaway"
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

    // ===== the panel =====
    PanelWindow {
        id: win

        screen: stageRoot.controller.targetScreen
        visible: stageRoot.controller.up || stage.lift < stage.hiddenLift || stageRoot.controller.settingsShown
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (BarPositionService.position === "bottom" || stageRoot.controller.settingsShown
                              || stageRoot.controller.useCatcher) ? WlrLayer.Overlay
                                                                  : WlrLayer.Top
        anchors {
            bottom: true
        }

        readonly property real bleed: Math.max(24, Math.ceil((topRoom + shownHeight) * 0.04))
        margins.bottom: -Math.ceil(bleed)
        WlrLayershell.namespace: "mizu-quickpanel"

        WlrLayershell.keyboardFocus: (stageRoot.controller.open && stageRoot.controller.launching) ? WlrKeyboardFocus.Exclusive
                                   : (panelFace.networkDialogOpen || stageRoot.controller.settingsOpen || stageRoot.controller.turningBack
                                      || stageRoot.controller.phoneKeysWanted) ? WlrKeyboardFocus.OnDemand
                                                                               : WlrKeyboardFocus.None

        mask: Region {
            item: hitRect
            Region { item: railHost }
            Region { item: setHit }
        }

        MouseArea {
            id: awayArea
            enabled: stageRoot.controller.useCatcher
            x: -20000
            y: -20000
            width: 40000
            height: 40000
            z: -1000
            acceptedButtons: Qt.AllButtons

            function over(item, px, py) {
                const p = awayArea.mapToItem(item, px, py)
                return p.x >= 0 && p.y >= 0 && p.x <= item.width && p.y <= item.height
            }

            onPressed: mouse => {
                if (over(hitRect, mouse.x, mouse.y) || over(railHost, mouse.x, mouse.y)
                        || over(setHit, mouse.x, mouse.y)) {
                    mouse.accepted = false
                    return
                }
                console.log("mizu click-away: pressed beside the phone (panel window)")
                stageRoot.controller.close()
            }
        }

        readonly property real uiScale: ShellScale.forScreen(stageRoot.controller.targetScreen)

        readonly property real fit: {
            const h = stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.height : 1080
            const room = h - stageRoot.barHeight - 4 - stageRoot.edgeMargin - stageRoot.headroom
            const natural = Math.max(0.3, Math.min(stageRoot.maxScale, room / phone.implicitHeight))
            const tall = phone.swing.top + Math.max(
                phone.implicitHeight * Math.min(1, Math.max(0.2, stageRoot.controller.peekEff)), railMaxY)
            const cap = (h - (stageRoot.barHeight + stageRoot.headroom) * uiScale) / Math.max(1, tall)
            return Math.max(0.3, Math.min(natural * uiScale, Math.max(natural, cap)))
        }

        readonly property real leftExtent: stageRoot.controller.flat2d
            ? Math.max((phone.screenCenterX + phone.swing.left) * fit, rightExtent)
            : (phone.screenCenterX + phone.swing.left) * fit

        readonly property real railRawX: phone.faceWidth + stageRoot.railGap
        readonly property real railRawY: stageRoot.controller.flat2d ? 197 : 276

        readonly property var railStaticBounds: {
            const x1 = railRawX + powerRail.pillFixedRight
            const x0 = x1 - powerRail.pillWidth
            const y0 = railRawY, y1 = railRawY + powerRail.implicitHeight
            let minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9
            for (const k of [1, 0.5, -0.4]) {
                const b = PM.baseFor(phone.faceWidth, phone.faceHeight, phone.thickness,
                                     phone.yaw + stageRoot.tiltYaw * k,
                                     phone.pitch + stageRoot.tiltPitch * k,
                                     phone.roll + stageRoot.tiltRoll * k,
                                     phone.perspective, phone.pose)
                for (const c of [[x0, y0], [x1, y0], [x0, y1], [x1, y1]]) {
                    const p = PM.apply(b, c[0], c[1], 0)
                    minX = Math.min(minX, p.x); maxX = Math.max(maxX, p.x)
                    minY = Math.min(minY, p.y); maxY = Math.max(maxY, p.y)
                }
            }
            return { minX: minX, maxX: maxX, minY: minY, maxY: maxY }
        }
        readonly property real railMinX: railStaticBounds.minX
        readonly property real railMaxX: railStaticBounds.maxX
        readonly property real railMinY: railStaticBounds.minY
        readonly property real railMaxY: railStaticBounds.maxY

        readonly property real rightExtent: (Math.max(phone.implicitWidth + phone.swing.right, railMaxX)
                                             - phone.screenCenterX) * fit

        readonly property real topRoom: stageRoot.headroom * uiScale + phone.swing.top * fit

        readonly property real shownHeight: Math.max(
            phone.implicitHeight * fit * Math.min(1, Math.max(0.2, stageRoot.controller.peekEff)),
            railMaxY * fit)

        function faceCutoffAt(x, extraPx, turn) {
            return QPM.faceCutoffAt(phone.faceWidth, phone.faceHeight, phone.thickness,
                                    phone.yaw, phone.pitch, phone.roll,
                                    stageRoot.tiltYaw, stageRoot.tiltPitch, stageRoot.tiltRoll,
                                    phone.perspective, phone.pose,
                                    shownHeight, fit, x, extraPx, turn)
        }
        readonly property real faceCutoffLeftY: faceCutoffAt(0)
        readonly property real faceCutoffRightY: faceCutoffAt(phone.faceWidth)

        readonly property real faceRevealLeft: QPM.faceRevealLeft(
            phone.faceWidth, phone.faceHeight, phone.thickness,
            phone.yaw, phone.pitch, phone.roll,
            stageRoot.tiltYaw, stageRoot.tiltPitch, stageRoot.tiltRoll,
            phone.perspective, phone.pose,
            shownHeight, fit, stageRoot.bounce)

        readonly property real alertLift: QPM.alertLift(
            phone.faceWidth, phone.faceHeight, phone.thickness,
            phone.yaw, phone.pitch, phone.roll,
            phone.perspective, phone.pose,
            shownHeight, fit, stageRoot.alertMargin, uiScale)

        onVisibleChanged: {
            if (!visible) {
                stageRoot.controller.alertMode = false
                routeAnim.stop()
                routePrep.stop()
                stageRoot.controller.setRoute(PR.open("quick"))
                stageRoot.controller.routeK = 0
                appsFace.reset()
            }
        }

        readonly property real monitorW: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.width : 1920
        readonly property real monitorH: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.height : 1080
        readonly property real baseW: Math.ceil(leftExtent + rightExtent)
        readonly property real baseH: Math.ceil(topRoom + shownHeight) + Math.ceil(bleed)

        readonly property real sFit: {
            const cap = Math.min((monitorW - 24) / (2 * sstage.halfW * sstage.grow),
                                 (monitorH - 24) / (2 * sstage.halfH * sstage.grow))
            return Math.max(0.3, Math.min(fit, cap))
        }

        readonly property var flipRoom: {
            const sp = sstage.phone
            const qcx = phone.screenCenterX, qcy = phone.screenCenterY
            const scx = sp.screenCenterX, scy = sp.screenCenterY
            const x0 = leftExtent - baseW / 2
            const u0 = baseH - (topRoom + qcy * fit)
            const u1 = Math.ceil(bleed) + monitorH / 2
            let needU = u0, needHalfW = Math.abs(x0)
            for (let i = -4; i <= 24; i++) {
                const p = i / 20
                const A = FM.quickScale(p, fit, sFit, stageRoot.flipDip)
                const As = A / FM.SIZE_RATIO
                const x = Math.abs(x0 * (1 - p))
                const u = u0 + (u1 - u0) * p
                const yw = phone.yaw + (sstage.yaw - phone.yaw) * p
                const pt = phone.pitch + (sstage.pitch - phone.pitch) * p
                const bq = PM.boundsFor(phone.faceWidth, phone.faceHeight, phone.thickness, phone.cornerRadius,
                                        yw, pt, phone.roll + FM.quickRoll(p), phone.perspective, phone.pose)
                const bs = PM.boundsFor(sp.faceWidth, sp.faceHeight, sp.thickness, sp.cornerRadius,
                                        yw, pt, sp.roll + FM.settingsRoll(p), sp.perspective, sp.pose)
                needU = Math.max(needU, u + (qcy - bq.minY) * A, u + (scy - bs.minY) * As)
                needHalfW = Math.max(needHalfW,
                                     x + Math.max(qcx - bq.minX, bq.maxX - qcx) * A,
                                     x + Math.max(scx - bs.minX, bs.maxX - scx) * As)
            }
            needU = Math.max(needU, u1 + sstage.halfH * sFit * sstage.grow)
            needHalfW = Math.max(needHalfW, sstage.halfW * sFit * sstage.grow)
            return { u: Math.min(needU + 4, monitorH + Math.ceil(bleed)),
                     halfW: Math.min(needHalfW + 4, monitorW / 2) }
        }
        readonly property real padX: Math.max(0, Math.ceil(flipRoom.halfW - baseW / 2))
        readonly property real padTop: Math.max(0, Math.ceil(flipRoom.u) - baseH)

        readonly property real setMidX: implicitWidth / 2
        readonly property real setMidY: implicitHeight - Math.ceil(bleed) - monitorH / 2

        readonly property real dpr: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.devicePixelRatio : 1
        implicitWidth: stageRoot.controller.flat2d ? 2 * Math.ceil((baseW + 2 * padX) / 2) : baseW + 2 * padX
        implicitHeight: stageRoot.controller.flat2d ? Math.ceil(baseH + padTop) : baseH + padTop

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: stageRoot.controller.settingsOpen

            Keys.onPressed: event => {
                if (!stageRoot.controller.settingsOpen) {
                    stageRoot.quickKeyPressed(event)
                    return
                }
                const face = sstage.face
                if (event.key === Qt.Key_Escape) {
                    if (face.hub)
                        stageRoot.controller.settingsBack()
                    else
                        face.showHub()
                } else if (event.key === Qt.Key_Backspace) {
                    face.showHub()
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))) {
                    face.step(1)
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                    face.step(-1)
                } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                    face.go(event.key - Qt.Key_1)
                } else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                           && event.text.length === 1 && event.text.charCodeAt(0) > 32 && event.text.charCodeAt(0) !== 127) {
                    face.typeIntoSearch(event.text)
                } else {
                    return
                }
                event.accepted = true
            }
        }

        Item {
            id: stage
            anchors.fill: parent

            property real lift: 100000
            property real tilt: 1
            property real flip: 0
            property real wob: 0
            property real sPop: 1
            property real sAlpha: 1
            property real sTilt: 0

            readonly property bool flipping: flipPrep.running || flipAnim.running
            readonly property bool quickInput: !(stageRoot.controller.settingsOpen && flip >= 1 && !flipping)

            readonly property real quickScale: FM.quickScale(flip, win.fit, win.sFit, stageRoot.flipDip)
            readonly property real quickAlpha: FM.quickAlpha(flip)
            readonly property real quickCX: restRect.x + phone.screenCenterX * win.fit
            readonly property real quickCY: restRect.y + phone.screenCenterY * win.fit
            readonly property real flipCX: quickCX + (win.setMidX - quickCX) * flip
            readonly property real flipCY: quickCY + (win.setMidY - quickCY) * flip

            property real rise: stageRoot.controller.alertMode ? win.alertLift : 0
            Behavior on rise {
                enabled: win.visible
                NumberAnimation {
                    duration: 320
                    easing.type: Easing.OutCubic
                }
            }

            property real buzzT: 0
            readonly property real buzzX: buzzOffset(0)
            readonly property real buzzY: buzzOffset(1) * 0.35

            readonly property bool direct: stageRoot.controller.flat2d && phone.flat && flip === 0 && wob === 0
            readonly property real faceMidX: buzzX + flipCX
            readonly property real faceMidY: lift + rise + buzzY + flipCY
            readonly property real faceLeftDev: ((win.monitorW - win.implicitWidth) / 2 + faceMidX) * win.dpr
                                                - phone.directW / 2
            readonly property real faceTopDev: (win.monitorH + Math.ceil(win.bleed) - win.implicitHeight + faceMidY) * win.dpr
                                               - phone.directH / 2
            readonly property real snapX: direct ? (Math.round(faceLeftDev) - faceLeftDev) / win.dpr : 0
            readonly property real snapY: direct ? (Math.round(faceTopDev) - faceTopDev) / win.dpr : 0

            function buzzOffset(axis) {
                return QPM.buzzOffset(axis, buzzT, stageRoot.buzzAmount, stageRoot.buzzPulses,
                                      stageRoot.buzzBurstMs, stageRoot.buzzGapMs, stageRoot.buzzHz)
            }

            readonly property real enterFrom: win.shownHeight + 2
            readonly property real exitTail: Math.ceil(win.shownHeight * 0.3 + phone.swing.top * win.fit)
            readonly property real hiddenLift: enterFrom + exitTail

            onHiddenLiftChanged: {
                if (stage.lift >= 100000)
                    return
                if (!stageRoot.controller.up && !exitAnim.running && !exitDelay.running)
                    stage.lift = stage.hiddenLift
            }

            property real exitPeak: 0
            property real exitPeakMs: 130

            Item {
                id: hitRect
                readonly property real drop: stageRoot.controller.alertMode ? win.alertLift : 0
                x: restRect.x
                y: restRect.y + drop
                width: stage.quickInput ? restRect.width + (stageRoot.controller.flat2d ? phone.powerStick : phone.buttonStick) * win.fit : 0
                height: stage.quickInput ? Math.max(0, restRect.height - drop) : 0
            }

            MouseArea {
                id: besidePhone

                x: hitRect.x
                y: hitRect.y
                width: hitRect.width
                height: hitRect.height
                z: -100
                enabled: stageRoot.controller.open
                acceptedButtons: Qt.AllButtons

                function overPhone(px, py) {
                    const p = besidePhone.mapToItem(phone, px, py)
                    return PM.insideConvex(phone.outlinePoly, p.x, p.y, 3)
                }

                onPressed: mouse => {
                    if (overPhone(mouse.x, mouse.y)) {
                        mouse.accepted = false
                        return
                    }
                    console.log("mizu click-away: pressed beside the phone, inside its box")
                    stageRoot.controller.close()
                }
            }

            Item {
                id: setHit
                x: win.setMidX - sstage.phone.screenCenterX * win.sFit
                y: win.setMidY - sstage.phone.screenCenterY * win.sFit
                width: stageRoot.controller.settingsOpen ? sstage.phone.implicitWidth * win.sFit : 0
                height: stageRoot.controller.settingsOpen ? sstage.phone.implicitHeight * win.sFit : 0
            }

            Item {
                id: restRect

                x: win.padX + win.leftExtent - phone.screenCenterX * win.fit
                y: win.padTop + win.topRoom
                width: phone.implicitWidth * win.fit
                height: win.shownHeight

                PhoneBody {
                    id: phone

                    powerButton: true
                    powerOn: panelFace.powerMenuOpen
                    onPowerClicked: panelFace.togglePowerMenu()
                    yaw: stageRoot.controller.flat2d ? 0 : 33
                    pitch: stageRoot.controller.flat2d ? 0 : 18
                    flat: stageRoot.controller.flat2d && stage.flip === 0 && !stage.flipping
                    plain: stageRoot.controller.flat2d
                    faceDirect: stage.direct

                    x: stage.buzzX + stage.flipCX - restRect.x - phone.screenCenterX * stage.quickScale + stage.snapX
                    y: stage.lift + stage.rise + stage.buzzY + stage.flipCY - restRect.y - phone.screenCenterY * stage.quickScale + stage.snapY
                    transformOrigin: Item.TopLeft
                    scale: stage.quickScale

                    opacity: stage.quickAlpha
                    visible: opacity > 0.001
                    enabled: stage.flip === 0 && !stage.flipping
                    windowShown: win.visible
                    moving: enterAnim.running || exitAnim.running
                            || exitDelay.running || !win.visible || stage.flipping || ring.running
                            || stageRoot.routing
                    busy: PanelActivity.busy
                    turnRoll: (stage.flipping || (stageRoot.ringKeepsLite && ring.running)) ? -90 : 0

                    rollOffset: stage.tilt * stageRoot.tiltRoll + FM.quickRoll(stage.flip) + stage.wob
                    pitchOffset: stage.tilt * stageRoot.tiltPitch + (sstage.pitchEnd - phone.pitch) * stage.flip + stage.wob * 0.5
                    yawOffset: stage.tilt * stageRoot.tiltYaw + (sstage.yawEnd - phone.yaw) * stage.flip

                    swingRoll: stageRoot.tiltRoll
                    swingPitch: stageRoot.tiltPitch
                    swingYaw: stageRoot.tiltYaw

                    renderScale: win.fit * (stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.devicePixelRatio : 1)

                    QuickPanelFace {
                        id: panelFace

                        opacity: 1 - FM.smooth(0.0, 0.7, stageRoot.controller.routeK)
                        y: -34 * stageRoot.controller.routeK
                        visible: opacity > 0.001
                        enabled: stageRoot.controller.faceScreen === "quick"
                        renderScale: phone.renderScale
                        wallpaperPath: PanelImages.phoneWallpaperFor(stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : "")
                        bannerSource: PanelImages.banner !== "" ? PanelImages.banner : stageRoot.controller.bannerSource
                        avatarSource: PanelImages.avatar !== "" ? PanelImages.avatar : stageRoot.controller.avatarSource
                        bannerFraming: PanelImages.banner !== "" ? PanelImages.framingFor("banner") : null
                        avatarFraming: PanelImages.avatar !== "" ? PanelImages.framingFor("avatar") : null
                        wallpaperFraming: PanelImages.phoneMode === "picture" ? PanelImages.framingFor("phone") : null
                        onBannerPickRequested: PanelImages.pick("banner", stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : "")
                        onAvatarPickRequested: PanelImages.pick("avatar", stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : "")
                        onBannerFrameRequested: PanelImages.frame("banner", false, stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : "")
                        onAvatarFrameRequested: PanelImages.frame("avatar", false, stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : "")
                        onBannerResetRequested: PanelImages.clear("banner")
                        onAvatarResetRequested: PanelImages.clear("avatar")

                        clockText: Qt.formatDateTime(clock.date, SettingsService.flag("time.use24h") ? "HH:mm" : "hh:mmAP")
                        dateText: Qt.formatDate(clock.date, "ddd, d  MMM")
                        userName: stageRoot.controller.source.userName
                        hostName: stageRoot.controller.source.hostName

                        downloadBps: stageRoot.controller.source.downloadBps
                        uploadBps: stageRoot.controller.source.uploadBps

                        networkKind: stageRoot.controller.source.networkKind
                        networkOn: stageRoot.controller.source.networkOn
                        networkDetail: stageRoot.controller.source.networkDetail
                        bluetoothOn: stageRoot.controller.source.bluetoothOn
                        bluetoothConnected: stageRoot.controller.source.bluetoothDevice !== ""
                        bluetoothDetail: stageRoot.controller.source.bluetoothDetail
                        microphoneOn: stageRoot.controller.source.microphoneOn
                        speakerOn: stageRoot.controller.source.speakerOn
                        microphoneVolume: stageRoot.controller.source.microphoneVolume
                        speakerVolume: stageRoot.controller.source.speakerVolume
                        brightnessMonitors: stageRoot.controller.source.brightnessMonitors
                        keepAwakeOn: stageRoot.controller.source.keepAwakeOn
                        notificationsOn: stageRoot.controller.source.notificationsOn
                        editing: stageRoot.controller.source.editing
                        nightLightOn: stageRoot.controller.source.nightLightOn
                        nightLightTemperature: stageRoot.controller.source.nightLightTemperature
                        nightLightAuto: stageRoot.controller.source.nightLightAuto
                        nightLightAutoFrom: stageRoot.controller.source.nightLightAutoFrom
                        nightLightAutoTo: stageRoot.controller.source.nightLightAutoTo
                        gameModeOn: stageRoot.controller.source.gameModeOn
                        darkModeOn: stageRoot.controller.source.darkModeOn
                        darkModeName: stageRoot.controller.source.darkModeName
                        powerProfileName: stageRoot.controller.source.powerProfileName
                        l2dOn: stageRoot.controller.source.l2dOn
                        l2dDetail: stageRoot.controller.source.l2dDetail
                        tiles: stageRoot.controller.source.tiles
                        tileColumns: stageRoot.controller.source.tileColumns
                        notifications: stageRoot.controller.notificationSource.entries
                        alertEntry: stageRoot.controller.notificationSource.toast
                        alertShown: stageRoot.controller.notificationSource.toastActive
                        alertOnly: stageRoot.controller.alertUp && !stageRoot.controller.open
                        visibleBottomLeft: win.faceCutoffLeftY
                        visibleBottomRight: win.faceCutoffRightY
                        visibleExtra: win.faceRevealLeft

                        wifiNetworks: stageRoot.controller.source.wifiNetworks
                        wifiScanning: stageRoot.controller.source.wifiScanning
                        wifiManualScanning: stageRoot.controller.source.wifiManualScanning
                        wifiConnectingSsid: stageRoot.controller.source.wifiConnectingSsid
                        wifiConnectError: stageRoot.controller.source.wifiConnectError
                        bluetoothDevices: stageRoot.controller.source.bluetoothDevices
                        bluetoothScanning: stageRoot.controller.source.bluetoothScanning
                        bluetoothManualScanning: stageRoot.controller.source.bluetoothManualScanning
                        bluetoothConnectingAddress: stageRoot.controller.source.bluetoothConnectingAddress
                        bluetoothConnectError: stageRoot.controller.source.bluetoothConnectError

                        speakerDevices: stageRoot.controller.source.speakerDevices
                        microphoneDevices: stageRoot.controller.source.microphoneDevices
                        speakerStreams: stageRoot.controller.source.speakerStreams
                        microphoneStreams: stageRoot.controller.source.microphoneStreams
                        audioDevicesScanning: stageRoot.controller.source.audioDevicesScanning
                        audioDevicesManualScanning: stageRoot.controller.source.audioDevicesManualScanning
                        audioDeviceSelectingId: stageRoot.controller.source.audioDeviceSelectingId

                        onNetworkToggled: stageRoot.controller.source.toggleNetwork()
                        onBluetoothToggled: stageRoot.controller.source.toggleBluetooth()
                        onMicrophoneToggled: stageRoot.controller.source.toggleMicrophone()
                        onSpeakerToggled: stageRoot.controller.source.toggleSpeaker()
                        onMicrophoneVolumeMoved: value => stageRoot.controller.source.setMicrophoneVolume(value)
                        onSpeakerVolumeMoved: value => stageRoot.controller.source.setSpeakerVolume(value)
                        onBrightnessMonitorMoved: (name, value) => stageRoot.controller.source.setMonitorBrightness(name, value)
                        onKeepAwakeToggled: stageRoot.controller.source.toggleKeepAwake()
                        onNotificationsToggled: stageRoot.controller.source.toggleNotifications()
                        onEditToggled: stageRoot.controller.source.toggleEditing()
                        onNightLightToggled: stageRoot.controller.source.toggleNightLight()
                        onNightLightTemperatureMoved: kelvin => stageRoot.controller.source.setNightLightTemperature(kelvin)
                        onNightLightAutoRequested: on => stageRoot.controller.source.setNightLightAuto(on)
                        onNightLightScheduleRequested: (from, to) => stageRoot.controller.source.setNightLightSchedule(from, to)
                        onGameModeToggled: stageRoot.controller.source.toggleGameMode()
                        onDarkModeToggled: stageRoot.controller.source.toggleDarkMode()
                        onPowerProfileCycled: stageRoot.controller.source.cyclePowerProfile()
                        onL2dToggled: stageRoot.controller.source.toggleL2d()
                        onTileActionRequested: id => stageRoot.controller.source.runTileAction(id)
                        onTileMoveRequested: (from, to) => stageRoot.controller.source.moveTile(from, to)
                        onTileResizeRequested: index => stageRoot.controller.source.resizeTile(index)
                        onTileRemoveRequested: index => stageRoot.controller.source.removeTile(index)
                        onTileAddRequested: id => stageRoot.controller.source.addTile(id)
                        onTileColumnsRequested: columns => stageRoot.controller.source.setTileColumns(columns)
                        onRefreshRequested: Quickshell.reload(true)
                        onSettingsRequested: stageRoot.controller.openSettings(stageRoot.controller.targetScreen)
                        onAlertActivated: {
                            if (alertTouch.busy)
                                return
                            stageRoot.controller.claim()
                            stageRoot.controller.notificationSource.hideToast()
                        }
                        onAlertDismissRequested: key => {
                            stageRoot.controller.claim()
                            stageRoot.controller.notificationSource.dismiss(key)
                            stageRoot.controller.notificationSource.hideToast()
                        }
                        onAlertClicked: key => {
                            if (stageRoot.controller.notificationSource.activate(key)) {
                                stageRoot.controller.notificationSource.hideToast()
                                stageRoot.controller.close()
                            } else {
                                stageRoot.controller.claim()
                                stageRoot.controller.notificationSource.hideToast()
                            }
                        }
                        onNotificationActivated: key => {
                            if (stageRoot.controller.notificationSource.activate(key))
                                stageRoot.controller.close()
                            else
                                stageRoot.controller.notificationSource.dismiss(key)
                        }
                        onNotificationDismissed: key => stageRoot.controller.notificationSource.dismiss(key)
                        onNotificationsDismissed: keys => stageRoot.controller.notificationSource.dismissMany(keys)
                        onNotificationsCleared: stageRoot.controller.notificationSource.clearAll()
                        onPanelCloseRequested: stageRoot.controller.close()

                        onNetworkDialogOpenChanged: {
                            stageRoot.controller.source.networkDialogOpen = networkDialogOpen
                            if (networkDialogOpen)
                                stageRoot.controller.source.scanWifi()
                        }
                        onBluetoothDialogOpenChanged: {
                            stageRoot.controller.source.bluetoothDialogOpen = bluetoothDialogOpen
                            if (bluetoothDialogOpen)
                                stageRoot.controller.source.scanBluetooth()
                        }
                        onWifiScanRequested: stageRoot.controller.source.scanWifi(true, true)
                        onWifiAdvancedRequested: {
                            stageRoot.controller.source.openNetworkSettings()
                            panelFace.networkDialogOpen = false
                            stageRoot.controller.close()
                        }
                        onWifiConnectRequested: (ssid, password) => stageRoot.controller.source.connectWifi(ssid, password)
                        onWifiDisconnectRequested: ssid => stageRoot.controller.source.disconnectWifi(ssid)
                        onBluetoothScanRequested: stageRoot.controller.source.scanBluetooth(true)
                        onBluetoothAdvancedRequested: {
                            stageRoot.controller.source.openBluetoothSettings()
                            panelFace.bluetoothDialogOpen = false
                            stageRoot.controller.close()
                        }
                        onBluetoothConnectRequested: address => stageRoot.controller.source.connectBluetoothDevice(address)
                        onBluetoothDisconnectRequested: address => stageRoot.controller.source.disconnectBluetoothDevice(address)

                        onAudioDialogKindChanged: {
                            stageRoot.controller.source.audioMixerActive = (audioDialogKind !== "")
                            if (audioDialogKind !== "")
                                stageRoot.controller.source.scanAudioDevices()
                        }
                        onAudioDeviceScanRequested: stageRoot.controller.source.scanAudioDevices(true)
                        onSpeakerDeviceSelected: id => stageRoot.controller.source.setDefaultSink(id)
                        onMicrophoneDeviceSelected: id => stageRoot.controller.source.setDefaultSource(id)
                        onSpeakerStreamVolumeChanged: (id, value) => stageRoot.controller.source.setStreamVolume("sink-input", id, value)
                        onSpeakerStreamMuteToggled: (id, muted) => stageRoot.controller.source.setStreamMuted("sink-input", id, muted)
                        onMicrophoneStreamVolumeChanged: (id, value) => stageRoot.controller.source.setStreamVolume("source-output", id, value)
                        onMicrophoneStreamMuteToggled: (id, muted) => stageRoot.controller.source.setStreamMuted("source-output", id, muted)
                        onSpeakerStreamDragStarted: id => stageRoot.controller.source.beginStreamDrag("sink-input", id)
                        onSpeakerStreamDragEnded: id => stageRoot.controller.source.endStreamDrag("sink-input", id)
                        onMicrophoneStreamDragStarted: id => stageRoot.controller.source.beginStreamDrag("source-output", id)
                        onMicrophoneStreamDragEnded: id => stageRoot.controller.source.endStreamDrag("source-output", id)
                    }

                    LauncherFace {
                        id: appsFace

                        opacity: FM.smooth(0.3, 1.0, stageRoot.controller.routeK)
                        y: 34 * (1 - stageRoot.controller.routeK)
                        visible: opacity > 0.001
                        enabled: stageRoot.controller.faceScreen === "apps" && stageRoot.controller.open

                        source: stageRoot.controller.appSource
                        renderScale: phone.renderScale
                        screenName: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : ""
                        visibleBottom: Math.min(win.faceCutoffLeftY, win.faceCutoffRightY)
                        visibleReach: Math.max(win.faceCutoffLeftY, win.faceCutoffRightY) + win.faceRevealLeft
                        clockText: panelFace.clockText
                        dateText: panelFace.dateText
                        downloadBps: stageRoot.controller.source.downloadBps
                        uploadBps: stageRoot.controller.source.uploadBps

                        onAppActivated: app => {
                            stageRoot.controller.close()
                            if (stageRoot.controller.appSource)
                                stageRoot.controller.appSource.launch(app)
                        }
                        onCloseRequested: stageRoot.controller.back()
                        onJumpRequested: n => stageRoot.controller.jump(n)
                        onDoneRequested: stageRoot.controller.close()
                        onPickerRequested: stageRoot.controller.close()
                        onColorPickedBack: hex => {
                            stageRoot.controller.openAppsOn(stageRoot.controller.focusedScreen())
                            stageRoot.runAppsText("color " + hex)
                        }
                    }
                }

                Item {
                    id: railHost
                    x: win.railMinX * win.fit
                    y: win.railMinY * win.fit - stageRoot.bounce * win.fit
                       + (stageRoot.controller.alertMode ? win.alertLift : 0)
                    width: stage.quickInput ? (win.railMaxX - win.railMinX) * win.fit : 0
                    height: stage.quickInput ? (win.railMaxY - win.railMinY) * win.fit + stageRoot.bounce * win.fit * 2 : 0
                }

                Item {
                    id: railTilt
                    visible: stage.flip === 0
                    x: phone.x
                    y: phone.y
                    transformOrigin: Item.TopLeft
                    scale: win.fit

                    PowerMenu {
                        id: powerRail
                        transform: Matrix4x4 {
                            matrix: phone.matrix(PM.trans(win.railRawX, win.railRawY, 0))
                        }
                        renderScale: phone.renderScale

                        open: panelFace.powerMenuOpen
                        onDismissRequested: panelFace.powerMenuOpen = false
                        onPowerOffRequested: stageRoot.controller.source.powerOff()
                        onRebootRequested: stageRoot.controller.source.reboot()
                        onLogoutRequested: stageRoot.controller.source.logout()
                        onLockRequested: {
                            stageRoot.controller.close()
                            stageRoot.controller.source.lock()
                        }
                        onSleepRequested: {
                            stageRoot.controller.close()
                            stageRoot.controller.source.sleep()
                        }
                        onHibernateRequested: {
                            stageRoot.controller.close()
                            stageRoot.controller.source.hibernate()
                        }
                        onFirmwareRequested: stageRoot.controller.source.firmwareReboot()
                        onSystemMonitorRequested: stageRoot.controller.source.openSystemMonitor()
                    }
                }

                Item {
                    id: alertTouch
                    anchors.fill: parent
                    enabled: stageRoot.controller.alertUp && !stageRoot.controller.open

                    readonly property real swipeAway: 40
                    readonly property bool busy: leftTap.pressed || middleTap.pressed || rightTap.pressed || alertSwipe.active

                    function putAway() {
                        stageRoot.controller.notificationSource.hideToast()
                    }

                    function removeIt() {
                        const t = stageRoot.controller.notificationSource.toast
                        if (t && t.key !== undefined)
                            stageRoot.controller.notificationSource.dismiss(t.key)
                        stageRoot.controller.notificationSource.hideToast()
                    }

                    TapHandler {
                        id: leftTap
                        acceptedButtons: Qt.LeftButton
                        gesturePolicy: TapHandler.DragThreshold
                        onTapped: stageRoot.controller.claim()
                    }

                    TapHandler {
                        id: middleTap
                        acceptedButtons: Qt.MiddleButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: alertTouch.putAway()
                    }

                    TapHandler {
                        id: rightTap
                        acceptedButtons: Qt.RightButton
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: alertTouch.removeIt()
                    }

                    DragHandler {
                        id: alertSwipe
                        target: null
                        xAxis.enabled: false
                        property real lastY: 0
                        onActiveTranslationChanged: lastY = activeTranslation.y
                        onActiveChanged: {
                            if (active)
                                lastY = 0
                            else if (lastY > alertTouch.swipeAway)
                                alertTouch.putAway()
                        }
                    }
                }
            }

            SettingsStage {
                id: sstage

                source: stageRoot.controller.source
                notificationSource: stageRoot.controller.notificationSource
                screenName: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.name : ""
                clockText: panelFace.clockText
                dateText: panelFace.dateText
                active: stageRoot.controller.settingsShown
                content: stageRoot.controller.landscape
                pixelRatio: stageRoot.controller.targetScreen ? stageRoot.controller.targetScreen.devicePixelRatio : 1
                gridOffsetX: stageRoot.controller.flat2d ? (win.monitorW - win.implicitWidth) / 2 : 0
                gridOffsetY: stageRoot.controller.flat2d ? win.monitorH + Math.ceil(win.bleed) - win.implicitHeight : 0

                fit: win.sFit
                centerX: stage.flipCX
                centerY: stage.flipCY
                flip: stage.flip
                quickFit: win.fit
                quickYaw: phone.yaw
                quickPitch: phone.pitch
                dipDepth: stageRoot.flipDip
                pop: stage.sPop
                alpha: stage.sAlpha
                tilt: stage.sTilt
                wob: stage.wob

                moving: settingsEnter.running || settingsExit.running || stage.flipping || ring.running || !win.visible
                busy: PanelActivity.busy
                turning: stage.flipping
                turnHold: stageRoot.ringKeepsLite && ring.running

                enabled: stageRoot.controller.settingsOpen && stage.flip >= 1 && !stage.flipping

                onCloseRequested: stageRoot.controller.settingsBack()
            }
        }
    }

    function runAppsText(seed) {
        appsFace.setText(seed)
    }
}
