import Quickshell
import QtQuick
import qs.services
import qs.modules.mizu.phone

// The launcher phone controller: always-resident Scope owning external API
// and a hybrid PhoneIdleGate + LazyLoader wrapping LauncherPhoneStage.
Scope {
    id: root

    // AppSource: the app index (`allApps`, `rank()`, `launch()`).
    required property var source

    // The Quick Panel: only one phone is up at a time.
    property var quickPanel: null

    property bool open: false
    // The window is mapped: from the moment it is asked for until the drop-out has finished.
    property bool shown: false
    property var targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    property real peek: SettingsService.get("panel.peek") / 100

    property real barHeight: 63
    property real edgeMargin: 10
    property real maxScale: 1
    property real headroom: 44
    property real cornerGap: 24

    property real bounce: 34
    property real tiltRoll: 12
    property real tiltPitch: 10
    property real tiltYaw: -6

    property var stageItem: null
    property var _pendingOps: []

    readonly property var face: stageItem ? stageItem.faceItem : null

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
        activeUse: root.open || root.shown || (root.stageItem !== null && root.stageItem.windowVisible)
    }

    LazyLoader {
        id: stageLoader
        active: idleGate.loaded
        LauncherPhoneStage {
            controller: root
        }
    }

    function focusedScreen() {
        return Compositor.focusedScreen()
    }

    function openOn(screen) {
        if (screen)
            targetScreen = screen
        open = true
    }

    function openWithText(screen, text) {
        if (screen)
            targetScreen = screen
        open = true
        runOnStage(st => st.applyText(text))
    }

    function close() {
        open = false
    }

    function toggleOn(screen) {
        if (open && (!screen || screen === targetScreen))
            close()
        else
            openOn(screen)
    }

    onOpenChanged: {
        if (open || stageItem || _pendingOps.length > 0)
            runOnStage(st => st.handleOpenChanged())
    }
}
