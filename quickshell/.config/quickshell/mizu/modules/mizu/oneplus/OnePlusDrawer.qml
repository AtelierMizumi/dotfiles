import QtQuick
import qs.modules.common.widgets

// Every app, most used first, or the matches for what is typed. The search field also hears what is typed on the home
// screen (`typed`), so a letter there starts a search at once.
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

    function clear() { field.text = "" }
    function listen() { field.forceActiveFocus() }

    Rectangle {
        id: bar
        x: 18
        y: 58
        width: parent.width - 36
        height: 52
        radius: 26
        color: OneLook.glass
        border { width: 1; color: OneLook.rim }

        MaterialIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: OneLook.ink }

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
            selectionColor: OneLook.active
            font { family: OneLook.sans; pixelSize: 17 }
            onTextEdited: root.typed()
            Keys.onEscapePressed: root.backRequested()
            Keys.onReturnPressed: go()
            Keys.onEnterPressed: go()
            Keys.onUpPressed: grid.moveCurrentIndexUp()
            Keys.onDownPressed: grid.moveCurrentIndexDown()
            function go() {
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
            color: OneLook.inkFaint
        }
    }

    WheelScroll { anchors.fill: grid; scroller: grid }

    GridView {
        id: grid
        x: 14
        y: 130
        width: 392
        height: parent.height - 130 - 24
        clip: true
        cellWidth: 98
        cellHeight: 108
        bottomMargin: 40
        model: root.shown ? root.entries : []
        reuseItems: true
        enabled: root.active
        keyNavigationEnabled: false
        onVerticalOvershootChanged: if (dragging && verticalOvershoot < -70) root.pulledDown()

        delegate: OneApp {
            required property var modelData
            required property int index
            entry: modelData
            appSource: root.phone.appSource
            picked: field.text !== "" && index === grid.currentIndex
            onLaunched: app => root.launched(app)
        }
    }

    OneText {
        anchors.centerIn: grid
        visible: root.shown && root.entries.length === 0
        text: OneLook.t("No app by that name", "Không có ứng dụng nào tên vậy")
        color: OneLook.inkSoft
    }
}
