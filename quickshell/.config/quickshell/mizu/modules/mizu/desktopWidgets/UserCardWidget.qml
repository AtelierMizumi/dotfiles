import QtQuick
import Quickshell
import qs.services
import "faces"

// Whose machine this is. Its state: services/UserCardService.qml.
//   qs -c mizu ipc call usercard toggle | resetPosition
DeskCard {
    id: root
    widgetId: "usercard"
    service: UserCardService
    cardWidth: 392
    cardHeight: 172
    firstX: 488; firstY: 564
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Minutes }
    face: ProfileFace { now: clock.date; live: root.live; texel: 2 * root.uiScale * (root.screen ? root.screen.devicePixelRatio : 1) }
}
