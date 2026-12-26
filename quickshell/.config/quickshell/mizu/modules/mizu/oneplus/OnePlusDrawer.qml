import QtQuick
import Quickshell
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.launcher

// Every app, most used first, or the matches for what is typed. The search field also hears what is typed on the home
// screen (`typed`), so a letter there starts a search at once. A word turns it into a card: calc, clip, color, emoji, web
// (LauncherExtras.qml), and system actions show as rows above the apps.
Item {
    id: root

    required property var phone
    property bool shown: false
    property bool active: false
    readonly property alias query: field.text
    readonly property var entries: !phone.appSource ? [] : field.text.trim() === "" ? phone.appSource.entries : phone.appSource.rankEntries(field.text)
    signal launched(var app)
    signal typed()
    signal backRequested()
    signal pulledDown()
    signal steered(int by)      // Up and Down, and Enter, while another screen of the phone is up
    signal entered()

    function clear() { field.text = "" }
    function listen() { field.forceActiveFocus() }

    GlassPane {
        id: bar
        x: 18
        y: 58
        width: parent.width - 36
        height: 52
        radius: 26
        continuous: false
        tint: Glass.fill

        GlassIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22 }

        TextInput {
            id: field
            // It keeps the keyboard on every screen of the phone. Disabling it would lose that; away from this screen
            // it is only too small to be clicked.
            x: 52
            width: root.active ? parent.width - 72 : 0
            height: root.active ? parent.height : 0
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: OneLook.ink
            selectionColor: Glass.blue
            font { family: OneLook.sans; pixelSize: 17 }
            onTextEdited: root.typed()
            Keys.onEscapePressed: root.backRequested()
            Keys.onReturnPressed: go()
            Keys.onEnterPressed: go()
            Keys.onUpPressed: move(-1)
            Keys.onDownPressed: move(1)
            Keys.onTabPressed: event => event.accepted = root.active && more.tab(1)
            Keys.onLeftPressed: event => event.accepted = more.cardMode === "emoji" && more.navigate(-1, 0)
            Keys.onRightPressed: event => event.accepted = more.cardMode === "emoji" && more.navigate(1, 0)
            function move(by) {
                if (!root.active)
                    root.steered(by)
                else if (!more.navigate(0, by) && more.moveRows(by, more.rowPick < 0, grid.currentIndex < 4) !== "rows")
                    by < 0 ? grid.moveCurrentIndexUp() : grid.moveCurrentIndexDown()
            }
            function go() {
                if (!root.active) {
                    root.entered()
                    return
                }
                if (more.enter(false))
                    return
                const e = root.entries[Math.max(0, grid.currentIndex)]
                if (root.active && e)
                    root.launched(e.app)
            }
            onTextChanged: grid.currentIndex = 0
            cursorVisible: root.active && activeFocus
        }

        OneText {
            x: 52
            anchors.verticalCenter: parent.verticalCenter
            visible: field.text === "" && field.preeditText === ""
            text: OneLook.t("Search apps", "Tìm ứng dụng")
            size: 17
            color: Glass.inkSoft
        }
    }

    WheelScroll { anchors.fill: grid; scroller: grid }

    ScriptModel {
        id: drawerModel
        values: root.entries
        objectProp: "key"
    }

    GridView {
        id: grid
        x: 14
        y: 122 + more.rowsHeight * more.scale
        width: 392
        height: parent.height - y - 24
        opacity: 1 - more.cardK
        visible: opacity > 0
        clip: true
        cellWidth: 98
        cellHeight: 108
        topMargin: 8                // room for the picked one's highlight
        bottomMargin: 40
        cacheBuffer: 432
        model: drawerModel
        reuseItems: true
        enabled: root.active && !more.cardShown
        keyNavigationEnabled: false
        onVerticalOvershootChanged: if (dragging && verticalOvershoot < -70) root.pulledDown()

        delegate: OneApp {
            required property var modelData
            required property int index
            entry: modelData
            appSource: root.phone.appSource
            picked: field.text !== "" && more.rowPick < 0 && index === grid.currentIndex
            onLaunched: app => root.launched(app)
        }
    }

    OneText {
        anchors.centerIn: grid
        visible: root.shown && root.entries.length === 0 && !more.cardShown && more.rows.length === 0
        text: OneLook.t("No app by that name", "Không có ứng dụng nào tên vậy")
        color: OneLook.inkSoft
    }

    // Laid out for a page 560 wide, and shown at ours.
    LauncherExtras {
        id: more
        x: 14
        y: 130
        scale: 392 / pageWidth
        transformOrigin: Item.TopLeft
        pageWidth: 560
        pageHeight: (root.height - 130 - 30) / scale
        query: field.text
        active: root.active
        present: root.shown
        enabled: root.active
        appCount: root.entries.length
        onDoneRequested: root.phone.close()
        onSetTextRequested: text => field.text = text
        onPickerRequested: root.phone.close()
        onColorPicked: hex => root.phone.openWithText(null, "color " + hex)
    }

    // A card asked for by name, from a key bind or a tile.
    function fill() {
        const text = root.phone.wantedText
        if (text === "")
            return
        field.text = text
        field.cursorPosition = text.length
    }
    Component.onCompleted: Qt.callLater(fill)
    Connections {
        target: root.phone
        function onWantedTextChanged() { root.fill() }
        function onDrawerOpenSeqChanged() {
            root.clear()
            grid.currentIndex = 0
            grid.positionViewAtBeginning()
        }
    }
}
