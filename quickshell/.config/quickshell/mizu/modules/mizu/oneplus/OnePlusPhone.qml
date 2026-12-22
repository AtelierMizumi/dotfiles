import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.mizu.phone

// The OnePlus phone (Settings > Quick > Phone model). Always resident and tiny; the window is built on the first
// opening and destroyed after `panel.idleUnloadSec` out of sight. The Quick Panel and the launcher hand their openings
// to it while it is the chosen phone (their `successor`).
Scope {
    id: root

    required property var source                // QuickSource
    required property var notificationSource
    required property var appSource
    property var classic: null                    // the classic phone: Settings and the power menu still live there
    property var launcher: null                 // and the clipboard here

    property bool open: false
    property string place: "home"               // home | drawer | control | notes, see OnePlusGesture.js
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property string screenName: targetScreen ? targetScreen.name : ""
    property var builtScreen: null              // the monitor the living window is on
    property bool rebuilding: false
    property double now: Date.now()

    readonly property var win: lazy.item

    function go(name) { place = name }

    function openOn(screen, name) {
        if (screen)
            targetScreen = screen
        place = name || "home"
        now = Date.now()
        if (win && builtScreen !== targetScreen) {
            // It cannot move to another monitor: build a new one there.
            rebuilding = true
            Qt.callLater(() => { root.builtScreen = root.targetScreen; root.rebuilding = false })
        } else if (!rebuilding) {
            builtScreen = targetScreen
        }
        if (appSource)
            appSource.sync()
        open = true
    }

    function toggleOn(screen, name) {
        const here = open && (!screen || screen === targetScreen)
        if (here && place === (name || "home"))
            close()
        else if (here)
            go(name || "home")
        else
            openOn(screen, name)
    }

    function close() { open = false }

    function openSettings() { const s = targetScreen; close(); if (classic) classic.openSettings(s) }
    function openPower() { const s = targetScreen; close(); if (classic) classic.togglePowerOn(s) }
    function openClipboard() { const s = targetScreen; close(); if (launcher) launcher.openWithText(s, "clip ") }
    function lock() { close(); LockState.lock() }
    function snip() { close(); snipTimer.restart() }

    Timer { id: snipTimer; interval: 450; onTriggered: root.source.runTileAction("screenSnip") }
    Timer { interval: 30000; repeat: true; running: root.open; onTriggered: root.now = Date.now() }

    // A monitor came or went: a window that lost its screen must not be mapped again.
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (!root.win)
                return
            root.close()
            root.rebuilding = true
            Qt.callLater(() => root.rebuilding = false)
        }
    }

    PhoneIdleGate {
        id: gate
        activeUse: root.open || (root.win !== null && root.win.shown)
    }

    LazyLoader {
        id: lazy
        active: gate.loaded && !root.rebuilding && root.builtScreen !== null
        OnePlusWindow { phone: root }
    }

    IpcHandler {
        target: "oneplus"
        function toggle(): void { root.toggleOn(Compositor.focusedScreen(), "home") }
        function go(name: string): void { root.openOn(Compositor.focusedScreen(), name) }
        function hide(): void { root.close() }
        function state(): string { return (root.open ? root.place : "away") + (root.win ? "" : " unloaded") }
    }
}
