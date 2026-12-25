import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.common.glass
import qs.modules.common.widgets

// The window of a desktop widget: one card on the wallpaper, under every window. It knows where the card stands (saved, on
// each monitor), lets it be dragged while the desktop is unlocked, and draws the glass. What is on the card is `face`.
//
//   DeskCard { widgetId: "clock"; service: ClockService; cardWidth: 500; cardHeight: 200; glass: false; face: ClockFace { } }
//
// The window covers the monitor and only the card takes clicks, so moving it moves an item and not a window. The service
// keeps the spot of the main copy (posX, posY, posScale, setPosition, persist), WidgetClones that of a copy on another monitor.
PanelWindow {
    id: win

    required property string widgetId
    required property var service
    required property Component face
    property real cardWidth: 392
    property real cardHeight: 176
    property real firstX: 72                       // where it goes on a screen it has never been on
    property real firstY: 104
    readonly property int margin: 12               // the least it keeps from the screen's edges
    property bool glass: true
    property bool wanted: true                     // there is something to show
    property bool deep: false                      // much text on it
    property bool typing: false                    // its face has text fields
    property string monitor: ""                    // "": the one it was last dropped on
    property bool clone: false                     // a copy on another monitor

    readonly property bool live: win.want || win.reveal > 0.001
    readonly property bool overLive2d: WallpaperService.covered(win.screen ? win.screen.name : "")
    readonly property alias faceItem: host.item
    readonly property alias card: card
    signal tapped(real x, real y)
    signal doubleTapped()
    signal menuWanted(real x, real y)

    // ===== the window =====
    readonly property string wantedScreen: win.monitor !== "" ? win.monitor : DesktopMonitors.homeFor(win.widgetId)
    screen: Quickshell.screens.find(s => s.name === win.wantedScreen) ?? DesktopMonitors.fallbackScreen
    readonly property real uiScale: ShellScale.forScreen(win.screen)
    readonly property real roomW: (win.screen ? win.screen.width : 0) / win.uiScale
    readonly property real roomH: (win.screen ? win.screen.height : 0) / win.uiScale

    // Not mapped while it is off: even an empty layer costs the compositor a blend on every frame.
    visible: win.service.loaded && win.live
    WlrLayershell.layer: win.overLive2d ? WlrLayer.Bottom : WlrLayer.Background
    WlrLayershell.namespace: "mizu-" + win.widgetId
    WlrLayershell.keyboardFocus: win.typing && keys.wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    mask: Region { item: touch }
    Item {
        id: touch
        readonly property real k: win.uiScale
        // Without glass it can only be dragged: while the desktop is locked the wallpaper gets the clicks.
        readonly property bool takes: win.live && (win.glass || EditMode.desktopDragAllowed)
        x: takes ? Math.round(card.x * k) : 0
        y: takes ? Math.round(card.y * k) : 0
        width: takes ? Math.ceil(card.width * k) : 1
        height: takes ? Math.ceil(card.height * k) : 1
    }
    // Over a moving wallpaper the blur would be worked out again for each of its frames: only the tint there.
    BackgroundEffect.blurRegion: win.glass && !win.overLive2d && win.reveal > 0.99 ? pane.blurRegion : null

    // ===== on and off =====
    readonly property bool want: win.service.shown && win.service.loaded && win.wanted
    property real reveal: 0
    property bool armed: false                     // no show while the saved state is being read
    onWantChanged: {
        appear.stop()
        if (!win.armed || Glass.reduced) {
            win.reveal = win.want ? 1 : 0
            return
        }
        appear.to = win.want ? 1 : 0
        appear.duration = win.want ? Glass.openMs : Glass.closeMs
        appear.easing.type = win.want ? Easing.OutBack : Easing.OutCubic
        appear.start()
    }
    NumberAnimation { id: appear; target: win; property: "reveal"; easing.overshoot: Glass.overshoot }
    Timer { interval: 800; running: win.service.loaded; onTriggered: win.armed = true }

    // ===== where it stands =====
    property bool placed: false                    // drawn only once it is on its spot
    readonly property var cloneSpot: win.clone ? WidgetClones.spot(win.widgetId, win.wantedScreen) : null
    readonly property bool spotReady: win.clone ? (WidgetClones.loaded && win.cloneSpot !== null) : win.service.loaded
    readonly property var spot: win.clone ? (win.cloneSpot ?? { x: -1, y: -1, scale: 0 })
        : ({ x: win.service.posX, y: win.service.posY, scale: win.service.posScale })

    function saveSpot(x, y) {
        if (win.clone)
            WidgetClones.setSpot(win.widgetId, win.wantedScreen, x, y, win.uiScale)
        else
            win.service.setPosition(x, y, win.screen ? win.screen.name : "", win.uiScale)
    }
    function resetPosition(): void {
        if (win.clone) {
            WidgetClones.clearSpot(win.widgetId, win.wantedScreen)
        } else {
            win.service.posX = -1
            win.service.posY = -1
        }
        win.place()
        win.saveSpot(card.x, card.y)
    }
    // Always whole pixels, or the lit edge is soft.
    function place(force) {
        if (win.roomW <= 0 || win.roomH <= 0 || drag.drag.active || settleX.running || settleY.running)
            return
        if (!force && (!win.spotReady || win.roomW < win.cardWidth || win.roomH < win.cardHeight))
            return
        const k = win.spot.scale > 0 ? win.spot.scale / win.uiScale : 1
        const fresh = win.spot.x < 0 || win.spot.y < 0
        card.x = Math.round(Math.max(win.margin, Math.min(fresh ? win.firstX : win.spot.x * k, win.roomW - win.cardWidth - win.margin)))
        win.wantedY = fresh ? win.firstY : win.spot.y * k
        win.stand()
        win.placed = true
    }
    // A card that grows past the screen's edge is pushed up by as much, frame by frame, and comes back down when it shrinks.
    property real wantedY: 0
    function stand() { card.y = Math.round(Math.max(win.margin, Math.min(win.wantedY, win.roomH - card.height - win.margin))) }
    // The window, the monitors and the scale settle over a few frames after a start.
    Timer {
        id: settle
        interval: 300
        onTriggered: {
            // Saved before the scale was kept with it: it was in pixels of the scale in use now.
            if (win.spotReady && win.spot.x >= 0 && win.spot.scale <= 0 && !drag.drag.active)
                win.saveSpot(win.spot.x, win.spot.y)
            win.place(!win.placed && win.service.loaded)
        }
    }
    Timer { id: follow; interval: 16; onTriggered: win.place() }      // a spot arrives as several properties
    onWidthChanged: { Qt.callLater(win.place); settle.restart() }
    onHeightChanged: { Qt.callLater(win.place); settle.restart() }
    onUiScaleChanged: { win.place(); settle.restart() }
    onScreenChanged: { win.place(); settle.restart() }
    onVisibleChanged: settle.restart()
    onSpotChanged: follow.restart()
    onSpotReadyChanged: { win.place(); settle.restart() }
    onCardHeightChanged: win.resize()
    Component.onCompleted: {
        win.reveal = win.want ? 1 : 0
        card.shownHeight = win.cardHeight
        win.place()
    }

    // Another size, because the user chose one: a spring like everywhere, and the card stays on the screen.
    function resize() {
        fit.stop()
        if (!win.armed || Glass.reduced) {
            card.shownHeight = win.cardHeight
            return
        }
        const bigger = win.cardHeight > card.shownHeight
        fit.to = win.cardHeight
        fit.duration = bigger ? Glass.openMs : Glass.closeMs
        fit.easing.type = bigger ? Easing.OutBack : Easing.OutCubic
        fit.start()
    }
    NumberAnimation { id: fit; target: card; property: "shownHeight"; easing.overshoot: Glass.overshoot }

    // ===== the card =====
    KeysOnPoint {
        id: keys

        ScaleHost {
            anchors.fill: parent
            factor: win.uiScale

            Item {
                id: card
                property real shownHeight: 0
                width: win.cardWidth
                height: Math.round(shownHeight)
                onHeightChanged: if (win.placed && !drag.active) win.stand()
                opacity: win.placed ? Math.min(1, win.reveal) : 0
                scale: 0.94 + 0.06 * win.reveal
                focus: true
                onXChanged: pane.moved()
                onYChanged: pane.moved()

                GlassPane { id: pane; anchors.fill: parent; visible: win.glass; unit: win.uiScale; radius: Glass.radiusCard; deep: win.deep || win.overLive2d }

                // What the pointer holds. The card follows it, and gives at the edges instead of stopping dead.
                Item {
                    id: hand
                    parent: card.parent
                    onXChanged: if (drag.active) card.x = Math.round(Glass.pull(x, win.margin, drag.mostX, 48))
                    onYChanged: if (drag.active) card.y = Math.round(Glass.pull(y, win.margin, drag.mostY, 48))
                }
                NumberAnimation { id: settleX; target: card; property: "x"; duration: Glass.reduced ? 0 : Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.bounce }
                NumberAnimation { id: settleY; target: card; property: "y"; duration: Glass.reduced ? 0 : Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.bounce }

                // Under the face: its buttons and fields come first, everything between them moves the card.
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: !EditMode.desktopDragAllowed ? Qt.ArrowCursor : (drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                    drag.target: EditMode.desktopDragAllowed ? hand : null
                    readonly property real mostX: Math.max(win.margin, win.roomW - card.width - win.margin)
                    readonly property real mostY: Math.max(win.margin, win.roomH - card.height - win.margin)
                    onPressed: { settleX.stop(); settleY.stop(); hand.x = card.x; hand.y = card.y }
                    onReleased: if (!active) win.place()          // caught on its way back and let go again
                    readonly property bool active: drag.drag.active
                    onActiveChanged: {
                        if (active)
                            return
                        const x = Math.round(Math.max(win.margin, Math.min(mostX, hand.x)))
                        const y = Math.round(Math.max(win.margin, Math.min(mostY, hand.y)))
                        win.wantedY = y
                        win.saveSpot(x, y)
                        settleX.to = x
                        settleY.to = y
                        settleX.restart()
                        settleY.restart()
                    }
                    onClicked: mouse => mouse.button === Qt.RightButton ? win.menuWanted(mouse.x, mouse.y) : win.tapped(mouse.x, mouse.y)
                    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) win.doubleTapped() }
                }
                Loader { id: host; anchors.fill: parent; sourceComponent: win.face }
            }
        }
    }
}
