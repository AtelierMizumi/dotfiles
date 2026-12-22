import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets
import qs.services
import qs.modules.common.widgets
import "OnePlusGesture.js" as G

// What the phone's display shows, 420 x 917: home, all apps, and two sheets pulled down over them. Drags are read by
// OnePlusGesture.js; the sheets follow the finger.
Item {
    id: root

    required property var phone
    required property var keys                    // OnePlusKeys
    readonly property string place: phone.place

    property string sheet: "control"              // the sheet on screen now, or the last one
    property bool dragging: false
    property real pull: G.isSheet(place) ? 1 : 0  // 0: no sheet, 1: all the way down
    property real rise: place === "drawer" ? 1 : 0
    readonly property bool covered: place === "power" || place === "cast"
    property real cover: covered ? 1 : 0
    Behavior on cover { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on pull { enabled: !root.dragging; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    Behavior on rise { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    onPlaceChanged: {
        if (G.isSheet(place))
            sheet = place
        if (place !== "drawer")
            drawer.clear()
        lists.dismiss()
    }
    Component.onCompleted: if (G.isSheet(place)) sheet = place

    function listen() { drawer.listen() }
    function back() {
        if (lists.busy)
            lists.dismiss()
        else if (place !== "home")
            phone.go("home")
        else
            phone.close()
    }
    function launch(app) {
        phone.close()
        phone.appSource.launch(app)
    }
    function follow(area) {
        const f = G.follow(place, area.centroid.pressPosition.x, area.pressY, area.dy, width, height)
        if (f.sheet !== "")
            sheet = f.sheet
        pull = f.pull
    }
    function letGo(area) {
        const next = G.release(place, area.centroid.pressPosition.x, area.pressY, area.dy, width, height)
        pull = Qt.binding(() => G.isSheet(root.place) ? 1 : 0)
        if (next === "away")
            phone.close()
        else
            phone.go(next)
    }

    Keys.onEscapePressed: phone.win.stepBack()      // from a field in one of the lists

    width: 420
    height: 917

    SystemClock { id: sys; precision: SystemClock.Minutes }
    readonly property string clock: Qt.formatTime(sys.date, SettingsService.flag("time.use24h") ? "HH:mm" : "h:mm")
    readonly property var battery: UPower.displayDevice
    readonly property string day: OneLook.day(sys.date)

    MouseArea { anchors.fill: parent }      // the display keeps its own taps: a tap beside the phone is what puts it away

    ClippingRectangle {
        anchors.fill: parent
        radius: 30
        color: OneLook.dark

        Image {
            id: wall
            anchors.fill: parent
            source: WallpaperService.imageFor(root.phone.screenName)
            sourceSize.height: 1400
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.34) }
                GradientStop { position: 0.4; color: Qt.rgba(0, 0, 0, 0.18) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.55) }
            }
        }

        OnePlusHome {
            anchors.fill: parent
            phone: root.phone
            clock: root.clock
            day: root.day
            opacity: Math.max(0, 1 - Math.max(root.pull * 3.2, root.rise * 2, root.cover * 2))
            visible: opacity > 0
            scale: 1 - 0.06 * Math.max(root.pull, root.rise)
            onLaunched: app => root.launch(app)
            onSearchRequested: root.phone.go("drawer")
        }

        // The blurred wallpaper everything but home stands on.
        Item {
            anchors.fill: parent
            opacity: Math.min(1, Math.max(root.pull * 3, root.rise * 2, root.cover * 2))
            visible: opacity > 0
            MultiEffect {
                anchors.fill: parent
                source: wall
                blurEnabled: true
                blur: 1
                blurMax: 64
                blurMultiplier: 1.4
                brightness: -0.12
                saturation: 0.15
                autoPaddingEnabled: false
            }
            Rectangle { anchors.fill: parent; color: Qt.rgba(0.03, 0.04, 0.08, 0.62) }
        }

        OnePlusDrawer {
            id: drawer
            width: parent.width
            height: parent.height
            y: (1 - root.rise) * 120
            opacity: Math.max(0, Math.min(1, root.rise * 2.4 - 0.45)) * (1 - root.pull)
            phone: root.phone
            shown: root.rise > 0
            active: root.place === "drawer"
            onLaunched: app => root.launch(app)
            onTyped: {
                if (root.phone.screenOff || root.covered || (root.place !== "drawer" && !SettingsService.flag("panel.typeToSearch")))
                    drawer.clear()
                else if (root.place !== "drawer")
                    root.phone.go("drawer")
            }
            onBackRequested: root.phone.win.stepBack()
            onSteered: by => root.place === "power" ? power.move(by) : root.place === "cast" ? cast.move(by) : undefined
            onEntered: root.place === "power" ? power.enter() : root.place === "cast" ? cast.enter() : undefined
            onPulledDown: root.phone.go("home")
        }

        component Sheet: Item {
            width: parent.width
            height: parent.height
            y: (root.pull - 1) * 90
            opacity: Math.max(0, Math.min(1, root.pull * 2.4 - 0.45))
        }

        Sheet {
            visible: opacity > 0 && root.sheet === "control"
            OnePlusControl { anchors.fill: parent; phone: root.phone; dialogs: lists; clock: root.clock; day: root.day }
        }
        Sheet {
            visible: opacity > 0 && root.sheet === "notes"
            OnePlusNotes { id: notes; anchors.fill: parent; phone: root.phone; clock: root.clock; day: root.day }
        }

        OnePlusPower { id: power; anchors.fill: parent; phone: root.phone; active: root.place === "power"; enabled: active; visible: opacity > 0
            opacity: active ? root.cover : 0; scale: 0.94 + 0.06 * root.cover }
        OnePlusCast { id: cast; anchors.fill: parent; phone: root.phone; active: root.place === "cast"; enabled: active; visible: opacity > 0
            opacity: active ? root.cover : 0; scale: 0.94 + 0.06 * root.cover }

        OneText { x: 28; y: 17; text: root.clock; size: 15; strong: true; opacity: 1 - Math.min(1, root.pull * 3) }
        Row {
            anchors { right: parent.right; rightMargin: 26 }
            y: 16
            spacing: 6
            MaterialIcon { visible: root.phone.source.bluetoothOn; name: "bluetooth"; size: 17; color: OneLook.ink }
            MaterialIcon { name: root.phone.source.networkKind === "ethernet" ? "settings_ethernet" : root.phone.source.wifiOn ? "wifi" : "wifi_off"; size: 17; color: OneLook.ink }
            Row {
                visible: root.battery !== null && root.battery.isLaptopBattery
                spacing: 2
                MaterialIcon { name: UPower.onBattery ? "battery_full" : "battery_charging_full"; size: 17; fill: 1; color: OneLook.ink }
                OneText { anchors.verticalCenter: parent.verticalCenter; text: root.battery ? Math.round(root.battery.percentage * 100) : ""; size: 13; strong: true }
            }
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: 21; height: 21; radius: 11; color: "black" }

        OnePlusDialogs { id: lists; phone: root.phone; onBusyChanged: if (!busy) root.listen() }

        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 9 }
            width: 132
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.9)
        }

        OnePlusGlow { anchors.fill: parent; phone: root.phone; clock: root.clock; day: root.day }
        OnePlusHud { anchors.fill: parent; phone: root.phone; keys: root.keys }
    }

    component Drag: DragHandler {
        id: drag
        property real pressY: centroid.pressPosition.y
        property real dy: 0         // kept: activeTranslation is back at 0 by the time the finger has let go
        target: null
        xAxis.enabled: false
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveChanged: {
            root.dragging = active
            if (active)
                dy = 0
            else
                root.letGo(drag)
        }
        onActiveTranslationChanged: {
            if (active) {
                dy = activeTranslation.y
                root.follow(drag)
            }
        }
    }

    // Anywhere, unless a list there scrolls by itself ...
    Drag { enabled: !lists.busy && !root.phone.screenOff && root.place !== "drawer" && !(root.place === "notes" && notes.scrolls) }

    // ... and always from the bottom edge.
    Item {
        id: edge
        anchors.bottom: parent.bottom
        width: parent.width
        height: 34
        Drag { enabled: !lists.busy && !root.phone.screenOff; pressY: root.height }
    }
}
