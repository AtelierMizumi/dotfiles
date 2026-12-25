import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.common
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.bar
import "IslandMath.js" as I
import "NoticeLine.js" as N
import "../../../common/functions/WeatherWords.js" as Weather

// The glass bar: three islands on the top or bottom edge. The outer two never change their width; the centre one fits the
// song or the notification it shows. One monitor's window; shell.qml makes one each.
//
// The window is only the strip while nothing is open, and as tall as the screen while an island is grown: it gets its
// height first, then the island starts, and it goes back after the last frame. On the bottom edge it is always tall,
// because a window that grows upwards shows its old picture in the wrong place for a frame.
PanelWindow {
    id: win

    required property var modelData
    required property var networkSource
    required property var traySource
    required property var phone
    screen: modelData.screen

    readonly property string barPosition: modelData.position
    readonly property bool bottom: win.barPosition === "bottom"
    readonly property string screenName: win.screen ? win.screen.name : ""
    readonly property real uiScale: ShellScale.forScreen(win.screen)
    readonly property int strip: Math.round(52 * win.uiScale)
    readonly property bool gameMode: GameModeService.enabled
    readonly property bool editing: win.screen !== null && EditMode.editing(win.screenName)

    WlrLayershell.namespace: "mizu-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: win.openSide !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    anchors { left: true; right: true; top: !win.bottom; bottom: win.bottom }
    exclusionMode: ExclusionMode.Normal
    // 10 px above the islands and 34 of island: niri's own gap follows evenly.
    exclusiveZone: win.autoHide ? 0 : Math.round(44 * win.uiScale)

    // ===== which island is open =====
    property string openSide: ""
    readonly property bool busy: win.openSide !== "" || left.grown || center.grown || right.grown
    readonly property bool tall: win.bottom || win.busy
    // Nearly the screen: another program that keeps an edge for itself takes its strip off this window.
    readonly property bool roomy: win.screen !== null && win.height >= Math.round(win.screen.height * 0.85)
    implicitHeight: win.tall && win.screen ? win.screen.height : win.strip

    function toggle(side) {
        if (win.gameMode || win.editing)
            return
        win.openSide = win.openSide === side ? "" : side
    }
    onOpenSideChanged: {
        // One panel at a time: the right one stands where the phone does.
        if (win.openSide === "right" && win.phone.open && win.phone.targetScreen === win.screen)
            win.phone.close()
    }
    Connections {
        target: win.phone
        function onOpenChanged() {
            if (win.phone.open && win.openSide === "right")
                win.openSide = ""
        }
    }
    onGameModeChanged: win.openSide = ""
    onEditingChanged: win.openSide = ""

    // ===== auto-hide: the same setting and the same line at the edge as the other bars =====
    readonly property bool autoHide: SettingsService.get("bar.hideMode") === "auto"
    readonly property bool wantedOut: !win.autoHide || hover.hovered || win.busy || grace.running || peekHold.running
    property real away: wantedOut ? 0 : 1
    Behavior on away { NumberAnimation { duration: Glass.closeMs; easing.type: Easing.OutCubic } }
    Timer { id: grace; interval: 450 }
    Timer { id: peekHold; interval: 2000 }
    function peek() { peekHold.restart() }
    onAwayChanged: { left.moved(); center.moved(); right.moved() }

    // Clicks between the islands belong to what is behind the bar, except while one is open: then they close it.
    mask: Region {
        regions: win.gameMode || win.editing ? [] : (win.busy ? [whole] : (win.away > 0.99 ? [edgeLine] : [leftArea, centerArea, rightArea]))
    }
    Region { id: whole; item: stage }
    Region { id: edgeLine; x: 0; y: win.bottom ? win.height - 3 : 0; width: win.width; height: 3 }
    Region { id: leftArea; item: left }
    Region { id: centerArea; item: center }
    Region { id: rightArea; item: right }

    BackgroundEffect.blurRegion: Region { regions: [left.blurRegion, center.blurRegion, right.blurRegion] }

    // ===== what it shows =====
    readonly property var modules: BarLayoutService.modulesFor(win.screenName)
    readonly property var places: I.rects(win.width / win.uiScale, win.gameMode
        ? { resources: false, status: false, notifications: false, privacy: false } : win.modules)
    function shows(name) { return win.modules[name] !== false }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    MediaSource { id: media }
    BatterySource { id: battery }
    WeatherSource { id: weather }
    ResourceSource { id: resources; interval: 2000; wanted: win.shows("resources") || win.openSide === "right" }

    readonly property var data_: ({
        cpu: BarProbe.fake.cpu ?? resources.cpuPercent,
        mem: BarProbe.fake.mem ?? resources.memPercent,
        down: BarProbe.fake.down ?? win.networkSource.downloadBps,
        up: BarProbe.fake.up ?? win.networkSource.uploadBps
    })
    readonly property alias clockDate: clock.date
    readonly property alias mediaSource: media
    readonly property alias batterySource: battery
    readonly property alias weatherSource: weather
    readonly property string weatherText: Weather.say(weather.conditionText, SettingsService.get("system.language") !== "en")
    readonly property alias resourceSource: resources

    // The window in front, by its app's name. It is one for all monitors: only the bar of the focused one names it.
    readonly property var activeWindow: Compositor.focusedOutput === "" || Compositor.focusedOutput === win.screenName ? ToplevelManager.activeToplevel : null
    readonly property string windowName: win.activeWindow ? win.appName(win.activeWindow.appId || "") : Glass.t("Desktop", "Màn hình")
    function appName(id) {
        const entry = id === "" ? null : DesktopEntries.heuristicLookup(id)
        if (entry && entry.name)
            return entry.name
        const last = String(id).split(".").pop()
        return last.charAt(0).toUpperCase() + last.slice(1)
    }

    // The status glyphs are looked up while some bar shows them (StatusIconsService counts).
    QtObject {
        property bool counted: false
        readonly property bool want: win.shows("status")
        onWantChanged: sync()
        function sync() {
            if (want === counted) return
            counted = want
            StatusIconsService.watch(want ? 1 : -1)
        }
        Component.onCompleted: sync()
        Component.onDestruction: if (counted) StatusIconsService.watch(-1)
    }

    // ===== notifications: one line in the centre island, then a count =====
    property var notices: []
    readonly property var notice: win.notices.length > 0 ? win.notices[0] : null
    property int seen: -1                    // the newest notification this bar knows of; -1: the history is not read yet
    readonly property var notes: win.phone ? win.phone.notificationSource : null
    function catchUp() { if (win.notes && win.notes.loaded) win.seen = N.latest(win.notes.entries) }
    onNotesChanged: win.catchUp()
    function restartNoticeTimer() {
        if (!win.notice || N.stays(win.notice)) {
            noticeTime.stop()
            return
        }
        noticeTime.interval = N.holdMs(win.notice)
        noticeTime.restart()
    }
    function present(n) {
        win.notices = N.push(win.notices, n)
        if (!noticeTime.running)
            win.restartNoticeTimer()
    }
    function passNotice() {
        win.notices = N.next(win.notices)
        if (win.notices.length > 0)
            win.restartNoticeTimer()
    }
    Timer { id: noticeTime; interval: 2500; onTriggered: if (!N.stays(win.notice)) win.passNotice() }
    onNoticeChanged: if (win.notice && !N.stays(win.notice)) win.restartNoticeTimer()
    Connections {
        target: win.notes
        function onLoadedChanged() { win.catchUp() }
        function onEntriesChanged() {
            const head = N.news(win.notes.entries, win.seen)
            if (!head)
                return
            win.seen = head.seq
            if ((SettingsService.get("notify.style") || "bar") !== "bar" || win.phone.open)
                return
            win.present({ key: head.key, app: head.app, title: head.title, critical: head.urgency === 2 })
        }
    }

    // ===== the tray's menus =====
    // TrayPopups was written for Bar.qml; this is what it asks its window for.
    readonly property int barStyle: 4
    readonly property bool vertical: false
    readonly property real stripSize: win.strip
    readonly property int popupGravity: win.bottom ? (Edges.Top | Edges.Right) : (Edges.Bottom | Edges.Right)
    function popupX(cx, cy, w, h) { return Math.max(8, Math.min(cx - w / 2, win.width - w - 8)) }
    function popupY(cx, cy, w, h) { return win.bottom ? win.height - win.strip : win.strip }
    TrayPopups { id: trayPopups; parentWindow: win; source: win.traySource; toggleAnchor: left; open: false }
    readonly property alias trayPopups: trayPopups

    // ===== the picture =====
    Item {
        id: stage
        anchors.fill: parent
        focus: win.openSide !== ""
        Keys.onEscapePressed: win.openSide = ""

        MouseArea { anchors.fill: parent; enabled: win.openSide !== ""; acceptedButtons: Qt.AllButtons; onPressed: win.openSide = "" }
        HoverHandler { id: hover; onHoveredChanged: if (!hovered && win.autoHide) grace.restart() }

        ScaleHost {
            anchors.fill: parent
            factor: win.uiScale

            Item {
                id: table
                width: parent.width
                height: parent.height
                opacity: win.editing ? 0 : 1
                visible: opacity > 0
                transform: Translate { y: win.away * (win.bottom ? 62 : -62) }
                Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }

                Island {
                    id: left
                    side: "left"; atBottom: win.bottom; unit: win.uiScale
                    x: win.places.left.x
                    width: win.gameMode ? 0 : win.places.left.width
                    open: win.openSide === "left" && win.roomy
                    head: LeftHead { bar: win }
                    body: WindowsPanel { bar: win }
                }
                Island {
                    id: center
                    readonly property real room: win.width / win.uiScale
                    readonly property real fits: I.center(win.places, center.room, center.headItem ? center.headItem.wantedWidth : 0)
                    // Its calendar needs 430; while that is open, a new song does not pull at it.
                    readonly property real goalWidth: win.openSide === "center" ? Math.max(430, win.places.center.width) : center.fits
                    property real span: win.places.center.width
                    side: "center"; atBottom: win.bottom; unit: win.uiScale
                    width: 2 * Math.round(center.span / 2)
                    x: Math.round((center.room - center.width) / 2)
                    onGoalWidthChanged: {
                        fit.stop()
                        if (Glass.reduced || !settled.done) {
                            center.span = center.goalWidth
                            return
                        }
                        const wider = center.goalWidth > center.span
                        fit.to = center.goalWidth
                        fit.duration = wider ? Glass.openMs : Glass.closeMs
                        fit.easing.type = wider ? Easing.OutBack : Easing.OutCubic
                        fit.start()
                    }
                    NumberAnimation { id: fit; target: center; property: "span"; easing.overshoot: Glass.overshoot }
                    // The first texts after a start arrive one by one: no show for those.
                    Timer { id: settled; property bool done: false; interval: 1500; running: true; onTriggered: done = true }
                    open: win.openSide === "center" && win.roomy
                    head: CenterHead { bar: win }
                    body: DayPanel { bar: win }
                }
                Island {
                    id: right
                    side: "right"; atBottom: win.bottom; unit: win.uiScale
                    x: win.places.right.x
                    width: win.gameMode ? 0 : win.places.right.width
                    open: win.openSide === "right" && win.roomy
                    head: RightHead { bar: win; wide: win.places.wide }
                    body: LoadPanel { bar: win }
                }
                PrivacyMark {
                    id: privacy
                    visible: win.shows("privacy") && !win.gameMode && opacity > 0
                    live: BarProbe.fake.mic ?? PrivacyService.active
                    screenLive: PrivacyService.screenLive
                    x: win.places.privacy.x
                    y: right.atBottom ? table.height - right.home - height : right.home
                }
            }
        }
    }

    // ===== for the tests =====
    function geometry() {
        const out = {}
        const note = (name, item) => {
            const p = item.mapToItem(null, 0, 0)
            out[name] = [p.x, p.y, item.width * win.uiScale, item.height * win.uiScale].map(v => Math.round(v * 100) / 100)
        }
        for (const island of [left, center, right]) {
            if (!island.visible) continue
            note(island.side, island)
            const marks = island.headItem ? island.headItem.marks : null
            for (const key in marks || {}) note(island.side + "." + key, marks[key])
        }
        note("privacy", privacy)
        return { screen: win.screenName, open: win.openSide, rects: out }
    }
    Component.onCompleted: BarProbe.add(win)
    Component.onDestruction: BarProbe.remove(win)
}
