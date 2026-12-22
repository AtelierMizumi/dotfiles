import QtQuick
import qs.services
import "OnePlusSpin.js" as S

// The keys on the phone's side. Power: a short press turns the display off and on, a hold opens the power menu.
// Volume: louder / quieter, again and again while held. The alert slider: Do Not Disturb.
Item {
    id: root

    required property var phone
    property real power: 0          // how far each is pressed, for the 3D body
    property real volume: 0
    readonly property real slider: phone.source.notificationsOn ? 0 : 1
    property string down: ""
    property int step: 0
    signal volumeShown()
    signal alertsShown()

    Behavior on power { NumberAnimation { duration: 90 } }
    Behavior on volume { NumberAnimation { duration: 90 } }

    function press(key, middle, y) {
        down = key
        if (key === "power") {
            power = 1
            hold.restart()
        } else if (key === "volume") {
            step = S.volumeKey(middle, y)
            volume = step
            change()
            again.interval = 420
            again.restart()
        } else if (key === "slider") {
            phone.source.toggleNotifications()
            alertsShown()
        }
    }

    function release(cancelled) {
        if (down === "power" && hold.running && !cancelled)
            phone.toggleScreen()
        hold.stop()
        again.stop()
        power = 0
        volume = 0
        down = ""
    }

    function change() {
        step > 0 ? OSDSource.volumeUp() : OSDSource.volumeDown()
        volumeShown()
    }

    Timer { id: hold; interval: S.HOLD; onTriggered: root.phone.openPower() }
    Timer { id: again; repeat: true; onTriggered: { interval = 110; root.change() } }
}
