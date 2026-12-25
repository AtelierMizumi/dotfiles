import QtQuick
import qs.modules.mizu.settings

// Settings on the phone held sideways: the pages of modules/mizu/settings, laid out for this display's shape.
FocusScope {
    id: root

    required property var phone
    property bool showing: false
    property bool calm: true            // the phone lies still: pages may be built
    property real density: 1

    width: 760 * 917 / 420
    height: 760
    Keys.onEscapePressed: phone.win.stepBack()

    function visit() {
        const page = phone.settingsPage
        if (page === "")
            return
        phone.settingsPage = ""
        view.goTo(page)
    }
    Component.onCompleted: Qt.callLater(visit)
    Connections { target: root.phone; function onSettingsPageChanged() { root.visit() } }

    SettingsView {
        id: view
        width: root.width
        height: root.height
        focus: true
        phone: root.phone
        active: root.showing
    }
    // the front camera
    Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: 19; color: "black" }

}
