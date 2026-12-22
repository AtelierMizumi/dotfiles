import QtQuick
import Quickshell
import qs.services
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
        if (page === "live2d")
            Qt.callLater(() => face.scrollToCard("desktop", "Live2D"))
        else
            face.goTo(page)
    }
    Component.onCompleted: Qt.callLater(visit)
    Connections { target: root.phone; function onSettingsPageChanged() { root.visit() } }

    SettingsFace {
        id: face
        width: root.width
        height: root.height
        focus: true
        source: root.phone.source
        notificationSource: root.phone.notificationSource
        screenName: root.phone.screenName
        clockText: Qt.formatTime(sys.date, SettingsService.flag("time.use24h") ? "HH:mm" : "hh:mmAP")
        dateText: Qt.locale("en_GB").toString(sys.date, "ddd, d MMM")
        active: root.showing
        calm: root.calm
        screenInset: 0
        cornerRadius: 54
        renderScale: root.density
        onCloseRequested: root.phone.go("home")
        onSearchLeft: root.forceActiveFocus()
    }
    // the front camera
    Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: 19; color: "black" }

    SystemClock { id: sys; precision: SystemClock.Minutes }
}
