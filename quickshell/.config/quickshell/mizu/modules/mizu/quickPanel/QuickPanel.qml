import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.services
import "PhoneRoute.js" as PR
import qs.modules.common
import qs.modules.mizu.phone

// The Quick Panel controller: always-resident Scope owning external API,
// PhoneRoute state, 6 IPC handlers, hot-edge trigger windows, notification
// connections, and a hybrid PhoneIdleGate + LazyLoader wrapping QuickPanelStage.
Scope {
    id: root

    required property var source
    required property var notificationSource
    property var barWindows: []
    property var picker: null
    property var appSource: null
    property var launcher: null
    // The OnePlus phone while it is the chosen one, else null: it then answers for the Quick and Apps screens. Settings,
    // the power menu and the search cards (calculator, clipboard, ...) stay here.
    property var successor: null

    property bool open: false
    readonly property bool onScreen: stageItem ? stageItem.windowVisible : false

    property var phoneRoute: PR.open("quick")
    readonly property string faceScreen: {
        const st = root.phoneRoute.stack
        for (let i = st.length - 1; i >= 0; i--) {
            if (st[i] === "apps" || st[i] === "quick")
                return st[i]
        }
        return "quick"
    }
    property real routeK: 0
    readonly property bool routing: stageItem ? stageItem.routing : false

    property bool settingsOpen: false
    property string landscape: "settings"
    readonly property bool wallpapersOpen: false
    property bool turningBack: false
    readonly property bool settingsShown: settingsOpen || (stageItem ? stageItem.settingsShown : false)

    readonly property bool launching: faceScreen === "apps" && !settingsShown
    property bool alertUp: false
    property bool alertMode: false
    readonly property bool up: open || alertUp

    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property url bannerSource: ""
    property url avatarSource: ""

    property bool hotEdge: SettingsService.flag("panel.hotEdge")
    property real hotWidth: 360
    property real hotHeight: 4
    property int hotDwell: SettingsService.get("panel.hotDwell")
    property real peek: SettingsService.get("panel.peek") / 100
    readonly property bool flat2d: Theme.quickFlat
    readonly property real peekEff: flat2d ? Math.min(1, peek * 1.10) : peek

    property double hotBlockedUntil: 0
    property bool skipEnter: false

    readonly property bool useCatcher: (open || settingsOpen) && !PanelImages.busy
    readonly property bool phoneKeysWanted: open && !settingsShown
        && (faceScreen === "apps" || (stageItem ? stageItem.powerMenuOpen : false) || SettingsService.flag("panel.typeToSearch"))

    readonly property var appsModes: ({
        calc: "calc ", clip: "clip ", color: "color ", emoji: "emoji ", web: "web "
    })

    // ===== lazy stage + pending intent queue =====
    property var stageItem: null
    property var _pendingOps: []

    function attachStage(st) {
        stageItem = st
        Qt.callLater(flushPendingOps)
    }

    function detachStage(st) {
        if (stageItem === st)
            stageItem = null
    }

    function runOnStage(fn) {
        if (stageItem && _pendingOps.length === 0) {
            fn(stageItem)
        } else {
            _pendingOps.push(fn)
            idleGate.wake()
        }
    }

    function flushPendingOps() {
        if (!stageItem || _pendingOps.length === 0)
            return
        const ops = _pendingOps
        _pendingOps = []
        for (let i = 0; i < ops.length; i++)
            ops[i](stageItem)
    }

    PhoneIdleGate {
        id: idleGate
        activeUse: root.up || root.settingsShown || (root.stageItem !== null && root.stageItem.windowVisible)
    }

    LazyLoader {
        id: stageLoader
        active: idleGate.loaded
        QuickPanelStage {
            controller: root
        }
    }

    function focusedScreen() {
        return Compositor.focusedScreen()
    }

    function stopRing() {
        if (stageItem)
            stageItem.stopRing()
    }

    function openOn(screen, entry) {
        stopRing()
        if (!open)
            setRoute(PR.open(entry || "quick"))
        if (settingsOpen) {
            if (open && (!screen || screen === targetScreen)) {
                turningBack = true
                settingsOpen = false
                setRoute(PR.go(phoneRoute, faceScreen))
                runOnStage(st => st.prepareTurnFromQuick())
            } else if (!open && (!screen || screen === targetScreen) && stageItem && stageItem.windowVisible) {
                turningBack = true
                settingsOpen = false
                skipEnter = true
                runOnStage(st => st.prepareTurnFromStandaloneSettings())
            } else {
                settingsOpen = false
                if (stageItem)
                    stageItem.resetFlipOnOtherMonitor()
            }
        }
        if (screen)
            targetScreen = screen
        open = true
    }

    function close() {
        alertUp = false
        turningBack = false
        open = false
        closeSettings()
    }

    function openSettings(screen) {
        openLandscape("settings", screen, "")
    }

    function goSettingsPage(name) {
        runOnStage(st => st.goSettingsPage(name))
    }

    function openWallpapers(screen, which) {
        openSettings(screen)
        goSettingsPage("appearance")
    }

    function toggleWallpapersOn(screen, which) {
        const same = !screen || screen === targetScreen
        if (settingsOpen && same)
            close()
        else
            openWallpapers(screen, which)
    }

    function showLandscape(kind) {
        if (landscape === kind)
            return
        landscape = kind
        runOnStage(st => st.restartLandscapeFocus())
    }

    function swapLandscape(kind, side) {
        if (landscape !== kind) {
            setRoute(PR.go(phoneRoute, kind))
            showLandscape(kind)
        }
    }

    function openLandscape(kind, screen, side) {
        if (settingsOpen) {
            swapLandscape(kind, side)
            return
        }
        turningBack = false
        if (stageItem)
            stageItem.stopBackSettleAndRing()
        landscape = kind
        runOnStage(st => st.restartLandscapeFocus())
        if (open && (!screen || screen === targetScreen)) {
            setRoute(PR.go(phoneRoute, kind))
            settingsOpen = true
            runOnStage(st => st.openSettingsFromQuick())
        } else {
            if (open)
                close()
            alertUp = false
            if (screen)
                targetScreen = screen
            setRoute(PR.open(kind))
            settingsOpen = true
            const wasCold = stageItem === null
            runOnStage(st => st.openStandaloneLandscape(wasCold))
        }
    }

    function settingsBack() {
        if (!settingsOpen)
            return
        const r = PR.back(phoneRoute)
        if (!r.closed) {
            const next = PR.top(r.state)
            if (next === "settings" || next === "wallpapers") {
                setRoute(r.state)
                showLandscape(next)
                return
            }
        }
        if (!open) {
            closeSettings()
            return
        }
        turningBack = true
        settingsOpen = false
        if (!r.closed)
            setRoute(r.state)
        runOnStage(st => st.prepareTurnFromQuick())
    }

    function closeSettings() {
        if (!settingsOpen)
            return
        turningBack = false
        settingsOpen = false
        if (stageItem || _pendingOps.length > 0)
            runOnStage(st => st.closeSettingsVisual())
    }

    function alert() {
        const wasUp = up
        if (!wasUp) {
            targetScreen = focusedScreen()
            alertMode = true
            alertUp = true
        }
        runOnStage(st => st.applyBuzz(wasUp))
    }

    function claim() {
        if (alertUp && !open)
            open = true
    }

    // Opens the quick settings on the chosen phone.
    function showOn(screen) {
        root.successor ? root.successor.openOn(screen, "control") : openOn(screen)
    }

    function toggleOn(screen) {
        if (root.successor && !settingsOpen) {
            root.successor.toggleOn(screen, "control")
            return
        }
        if (settingsOpen && (!screen || screen === targetScreen)) {
            if (open)
                setRoute(PR.home(phoneRoute))
            openOn(screen)
            return
        }
        if (open && (!screen || screen === targetScreen))
            close()
        else
            openOn(screen)
    }

    function setRoute(state) {
        phoneRoute = state
    }

    onFaceScreenChanged: {
        const want = faceScreen === "apps" ? 1 : 0
        if (!stageItem || !stageItem.windowVisible) {
            routeK = want
            if (stageItem)
                stageItem.stopRouteAnim()
        } else {
            runOnStage(st => st.syncFace())
        }
    }

    function closeQuickDialogs() {
        if (stageItem)
            stageItem.closeQuickDialogs()
    }

    function goApps(seed) {
        if (!open || settingsShown)
            return
        if (faceScreen === "apps") {
            if (seed)
                runOnStage(st => st.appendAppsText(seed))
            return
        }
        closeQuickDialogs()
        runOnStage(st => {
            st.resetAppsFace()
            if (seed)
                st.appendAppsText(seed)
        })
        setRoute(PR.go(phoneRoute, "apps"))
    }

    function openAppsOn(screen) {
        root.successor ? root.successor.openOn(screen, "drawer") : openAppsHere(screen)
    }

    function openAppsHere(screen) {
        if (open && !settingsShown && (!screen || screen === targetScreen)) {
            goApps("")
            return
        }
        const wasOpen = open
        runOnStage(st => st.resetAppsFace())
        openOn(screen, "apps")
        if (wasOpen)
            setRoute(PR.open("apps"))
    }

    function toggleAppsOn(screen) {
        if (root.successor) {
            root.successor.toggleOn(screen, "drawer")
            return
        }
        if (open && !settingsShown && faceScreen === "apps" && (!screen || screen === targetScreen))
            close()
        else
            openAppsOn(screen)
    }

    function openAppsMode(screen, name, toggle) {
        const key = String(name || "").trim().toLowerCase()
        const seed = appsModes[key] || ""
        const here = open && !settingsShown && faceScreen === "apps" && (!screen || screen === targetScreen)
        if (here) {
            if (toggle && seed !== "" && stageItem && stageItem.appsQuery().toLowerCase().indexOf(key) === 0) {
                close()
                return
            }
            runOnStage(st => st.setAppsText(seed))
            return
        }
        if (seed === "") {
            openAppsOn(screen)
            return
        }
        openAppsHere(screen)
        runOnStage(st => st.appendAppsText(seed))
    }

    function homeNow() {
        if (!open)
            return
        setRoute(PR.home(phoneRoute))
        if (settingsOpen)
            settingsBack()
    }

    function back() {
        if (settingsOpen) {
            settingsBack()
            return
        }
        if (!open) {
            close()
            return
        }
        const r = PR.back(phoneRoute)
        if (r.closed) {
            close()
            return
        }
        setRoute(r.state)
    }

    function jump(n) {
        const name = PR.byNumber(n)
        if (name === "quick")
            homeNow()
        else if (name === "apps")
            goApps("")
        else if (name === "settings")
            openSettings(targetScreen)
        else if (name === "wallpapers")
            openWallpapers(targetScreen)
    }

    function runBuiltin(id) {
        if (id === "settings") {
            openSettings(targetScreen)
            return
        }
        if (id === "wallpapers")
            openWallpapers(targetScreen)
    }

    function goOn(screen, name) {
        if (name === "quick") {
            if (open && (!screen || screen === targetScreen))
                homeNow()
            else
                showOn(screen)
        } else if (name === "apps") {
            openAppsOn(screen)
        } else if (name === "settings") {
            openSettings(screen)
        } else if (name === "wallpapers") {
            openWallpapers(screen)
        } else if (name === "power" || name === "session") {
            togglePowerOn(screen)
        }
    }

    function togglePowerOn(screen) {
        if (open && !settingsShown && stageItem && stageItem.powerMenuOpen
            && (!screen || screen === targetScreen)) {
            close()
            return
        }
        if (!open || settingsShown || faceScreen !== "quick")
            openOn(screen)
        runOnStage(st => st.setPowerMenuOpen(true))
    }

    onOpenChanged: {
        if (open) {
            alertUp = false
            alertMode = false
            runOnStage(st => st.restartFocusTimer())
        }
    }

    onUpChanged: {
        if (up) {
            runOnStage(st => st.applyUpEnter())
        } else {
            hotBlockedUntil = Date.now() + 1200
            if (stageItem || _pendingOps.length > 0)
                runOnStage(st => st.applyUpExit())
        }
    }

    // ===== alerts =====
    Connections {
        target: root.notificationSource

        function onAlerted(entry) {
            root.alert()
        }

        function onToastActiveChanged() {
            if (!root.notificationSource.toastActive && root.alertUp && !root.open)
                root.alertUp = false
        }
    }

    // ===== IPCs =====
    IpcHandler {
        target: "quickpanel"
        function toggle(): void { root.toggleOn(root.focusedScreen()) }
        function show(): void { root.showOn(root.focusedScreen()) }
        function hide(): void { root.successor?.close(); root.close() }
        function keepAwake(): void { root.source.toggleKeepAwake() }
    }

    IpcHandler {
        target: "phone"
        function toggle(): void { root.toggleOn(root.focusedScreen()) }
        function show(): void { root.showOn(root.focusedScreen()) }
        function hide(): void { root.successor?.close(); root.close() }
        function go(name: string): void { root.goOn(root.focusedScreen(), name) }
        function back(): void { root.back() }
        function home(): void { root.homeNow() }
    }

    IpcHandler {
        target: "launcherphone"
        function toggle(): void {
            if (root.open && !root.settingsShown && root.faceScreen === "apps")
                root.close()
            else
                root.openAppsOn(root.focusedScreen())
        }
        function show(): void { root.openAppsOn(root.focusedScreen()) }
        function hide(): void { if (root.open && root.faceScreen === "apps") root.close() }
        function mode(name: string): void { root.openAppsMode(root.focusedScreen(), name, false) }
        function toggleMode(name: string): void { root.openAppsMode(root.focusedScreen(), name, true) }
    }

    IpcHandler {
        target: "applauncher"
        function toggle(): void { root.toggleAppsOn(root.focusedScreen()) }
        function show(): void { root.openAppsOn(root.focusedScreen()) }
        function hide(): void { if (root.open && root.faceScreen === "apps") root.close() }
    }

    IpcHandler {
        target: "wallpaperpicker"
        function toggle(): void { root.toggleWallpapersOn(root.focusedScreen()) }
        function show(): void { root.openWallpapers(root.focusedScreen()) }
        function hide(): void { if (root.settingsOpen) root.close() }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void {
            if (root.settingsOpen)
                root.close()
            else
                root.openSettings(root.focusedScreen())
        }
        function show(): void { root.openSettings(root.focusedScreen()) }
        function hide(): void { if (root.settingsOpen) root.close() }
        function page(name: string): void {
            if (name === "live2d" || name === "l2d") {
                root.openSettings(root.focusedScreen())
                root.runOnStage(st => Qt.callLater(() => st.scrollToLive2d()))
                return
            }
            root.openSettings(root.focusedScreen())
            root.goSettingsPage(name)
        }
    }

    // ===== the hot edge =====
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: hot
            required property var modelData

            screen: modelData
            visible: root.hotEdge
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            anchors {
                bottom: true
            }
            implicitWidth: root.hotWidth
            implicitHeight: root.hotHeight

            property bool armed: true

            Item {
                anchors.fill: parent

                HoverHandler {
                    onHoveredChanged: {
                        if (!hovered) {
                            hot.armed = true
                            dwell.stop()
                        } else if (root.open || root.settingsOpen || (root.successor && root.successor.open) || Date.now() < root.hotBlockedUntil) {
                            hot.armed = false
                        } else if (hot.armed) {
                            dwell.restart()
                        }
                    }
                }
            }

            Timer {
                id: dwell
                interval: Math.max(1, root.hotDwell)
                onTriggered: {
                    hot.armed = false
                    root.showOn(hot.modelData)
                }
            }
        }
    }
}
