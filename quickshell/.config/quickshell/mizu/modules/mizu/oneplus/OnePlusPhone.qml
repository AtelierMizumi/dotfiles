import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import "../../../services/ToggleParse.js" as P

// The phone: quick settings, notifications, apps and search, Settings, the power menu and the screen selector (Super+P).
// Always resident and tiny; the window is built on the first opening and destroyed after `panel.idleUnloadSec` out of
// sight. Which phone it looks like: OnePhones.qml.
Scope {
    id: root

    required property var source                // QuickSource
    required property var notificationSource
    required property var appSource

    property bool open: false
    property string place: "home"               // home | drawer | control | notes | power | cast | settings
    property bool screenOff: false              // the power key: only the clock glows
    property string settingsPage: ""            // the page Settings should turn to
    property string wantedText: ""              // what the search field should hold ("clip ", "calc ", ...)
    property int drawerOpenSeq: 0               // bumped on every normal Super+D open so the search field always clears
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property string screenName: targetScreen ? targetScreen.name : ""
    property var builtScreen: null              // the monitor the living window is on
    property bool rebuilding: false
    property double now: Date.now()

    readonly property var win: lazy.item

    // The programs behind the tiles: asked how things are while the phone is open, never otherwise.
    readonly property var tools: [VpnService, EqService, InputMethodService, DisplayModeService, WaydroidService]
    Component.onCompleted: QuietTimer.refresh()      // a quiet hour may have outlived the shell

    function go(name) {
        screenOff = false
        place = name
    }

    function openOn(screen, name, keepText) {
        if (screen)
            targetScreen = screen
        screenOff = false
        const want = name || "home"
        if (!keepText) {
            wantedText = ""
            if (want === "drawer")
                drawerOpenSeq++
        }
        place = want
        now = Date.now()
        if (win && builtScreen !== targetScreen) {
            // It cannot move to another monitor: build a new one there.
            rebuilding = true
            Qt.callLater(() => { root.builtScreen = root.targetScreen; root.rebuilding = false })
        } else if (!rebuilding) {
            builtScreen = targetScreen
        }
        if (want === "drawer" && appSource)
            syncTimer.restart()
        open = true
    }

    function toggleOn(screen, name) {
        const here = open && (!screen || screen === targetScreen)
        const want = name || "control"
        if (here && place === want)
            close()
        else if (here) {
            if (want === "drawer") {
                wantedText = ""
                drawerOpenSeq++
                if (appSource)
                    syncTimer.restart()
            }
            go(want)
        } else
            openOn(screen, want)
    }

    function close() { open = false }

    // The search field, holding this: a card's word ("clip ", "emoji ", ...) or anything else.
    function openWithText(screen, text) {
        openOn(screen, "drawer", true)
        wantedText = ""
        wantedText = text
    }
    function openMode(name, toggle) {
        const word = String(name || "").trim().toLowerCase()
        const known = ["calc", "clip", "color", "emoji", "web"].includes(word)
        if (toggle && open && place === "drawer")
            close()
        else if (known)
            openWithText(focused(), word + " ")
        else
            openOn(focused(), "drawer")
    }

    function openSettings(screen, page) {
        openOn(screen ?? targetScreen, "settings")
        settingsPage = page || ""
    }
    function openPower() { openOn(targetScreen, "power") }
    function openClipboard() { openWithText(targetScreen, "clip ") }
    function lock() { close(); LockState.lock() }
    function snip() { close(); snipTimer.restart() }
    function toggleScreen() { screenOff = !screenOff }

    function focused() { return Compositor.focusedScreen() }

    Timer { id: snipTimer; interval: 450; onTriggered: root.source.runTileAction("screenSnip") }
    Timer { id: syncTimer; interval: 35; onTriggered: if (root.open && root.appSource) root.appSource.sync() }
    Timer { id: toolsTimer; interval: 40; onTriggered: { if (root.open) for (const tool of root.tools) tool.watched = true } }
    Timer {
        id: prewarmTimer
        interval: 1500
        running: !GameModeService.enabled && !LockState.desktopAsleep
        onTriggered: {
            if (gate.loaded || root.rebuilding || GameModeService.enabled || LockState.desktopAsleep)
                return
            const scr = root.focused() ?? root.targetScreen
            if (!scr)
                return
            root.targetScreen = scr
            root.builtScreen = scr
            gate.wake()
        }
    }
    Connections {
        target: GameModeService
        function onEnabledChanged() {
            if (!GameModeService.enabled && !LockState.desktopAsleep)
                prewarmTimer.restart()
        }
    }
    Connections {
        target: LockState
        function onDesktopAsleepChanged() {
            if (!LockState.desktopAsleep && !GameModeService.enabled)
                prewarmTimer.restart()
        }
    }
    Timer { interval: 30000; repeat: true; running: root.open; onTriggered: root.now = Date.now() }

    // A monitor came or went: a window that lost its screen must not be mapped again. An open phone comes back, on its own
    // monitor if that is still there, else on the laptop's.
    property string comeBack: ""
    function settle() {
        const name = P.landing(Quickshell.screens.map(s => s.name), screenName)
        if (name === "")
            return                         // none at this moment; the next one says so again
        targetScreen = Quickshell.screens.find(s => s.name === name)
        builtScreen = targetScreen
        rebuilding = false
        if (comeBack !== "")
            openOn(targetScreen, comeBack)
        comeBack = ""
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.open)
                root.comeBack = root.place
            if (root.win || root.rebuilding) {
                root.close()
                root.rebuilding = true
                Qt.callLater(root.settle)
            }
        }
    }

    IdleGate {
        id: gate
        activeUse: root.open || (root.win !== null && root.win.shown)
        forceUnload: GameModeService.enabled || LockState.desktopAsleep
    }
    Binding { target: OnePhones; property: "wanted"; value: gate.loaded }

    LazyLoader {
        id: lazy
        active: gate.loaded && !root.rebuilding && root.builtScreen !== null
        OnePlusWindow { phone: root }
    }

    // ===== IPC: the names the key binds and scripts use =====
    IpcHandler {
        target: "phone"
        function toggle(): void { root.toggleOn(root.focused(), "control") }
        function show(): void { root.openOn(root.focused(), "control") }
        function hide(): void { root.close() }
        function go(name: string): void {
            const place = ({ quick: "control", apps: "drawer", wallpapers: "settings", session: "power" })[name] ?? name
            if (place === "settings")
                root.openSettings(root.focused(), name === "wallpapers" ? "appearance" : "")
            else if (["home", "drawer", "control", "notes", "power", "cast"].includes(place))
                root.openOn(root.focused(), place)
        }
        function back(): void { if (root.open && root.win) root.win.stepBack() }
        function home(): void { root.openOn(root.focused(), "home") }
        function state(): string { return (root.open ? root.place : "away") + (root.screenOff ? " dark" : "") + (root.win ? "" : " unloaded") }
    }
    IpcHandler {
        target: "quickpanel"
        function toggle(): void { root.toggleOn(root.focused(), "control") }
        function show(): void { root.openOn(root.focused(), "control") }
        function hide(): void { root.close() }
        function keepAwake(): void { root.source.toggleKeepAwake() }
    }
    IpcHandler {
        target: "launcherphone"
        function toggle(): void { root.toggleOn(root.focused(), "drawer") }
        function show(): void { root.openOn(root.focused(), "drawer") }
        function hide(): void { if (root.place === "drawer") root.close() }
        function mode(name: string): void { root.openMode(name, false) }
        function toggleMode(name: string): void { root.openMode(name, true) }
    }
    IpcHandler {
        target: "applauncher"
        function toggle(): void { root.toggleOn(root.focused(), "drawer") }
        function show(): void { root.openOn(root.focused(), "drawer") }
        function hide(): void { if (root.place === "drawer") root.close() }
    }
    IpcHandler {
        target: "wallpaperpicker"
        function toggle(): void { root.open && root.place === "settings" ? root.close() : root.openSettings(root.focused(), "appearance") }
        function show(): void { root.openSettings(root.focused(), "appearance") }
        function hide(): void { if (root.place === "settings") root.close() }
    }
    IpcHandler {
        target: "settings"
        function toggle(): void { root.open && root.place === "settings" ? root.close() : root.openSettings(root.focused(), "") }
        function show(): void { root.openSettings(root.focused(), "") }
        function hide(): void { if (root.place === "settings") root.close() }
        function page(name: string): void { root.openSettings(root.focused(), name === "l2d" ? "live2d" : name) }
    }

    // ===== the hot edge: rest the pointer at the bottom centre =====
    readonly property bool hotEdge: SettingsService.flag("panel.hotEdge")
    readonly property real hotWidth: 360
    readonly property real hotHeight: 4
    property double hotBlockedUntil: 0
    onOpenChanged: {
        if (open) {
            toolsTimer.restart()
        } else {
            toolsTimer.stop()
            syncTimer.stop()
            for (const tool of tools)
                tool.watched = false
            hotBlockedUntil = Date.now() + 1200
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: hot
            required property var modelData
            property bool armed: true

            screen: modelData
            visible: root.hotEdge
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true }
            implicitWidth: root.hotWidth
            implicitHeight: root.hotHeight

            Item {
                anchors.fill: parent
                HoverHandler {
                    onHoveredChanged: {
                        if (!hovered) {
                            hot.armed = true
                            dwell.stop()
                        } else if (root.open || Date.now() < root.hotBlockedUntil) {
                            hot.armed = false
                        } else if (hot.armed) {
                            dwell.restart()
                        }
                    }
                }
            }
            Timer {
                id: dwell
                interval: Math.max(1, SettingsService.get("panel.hotDwell"))
                onTriggered: {
                    hot.armed = false
                    root.openOn(hot.modelData, "control")
                }
            }
        }
    }
}
