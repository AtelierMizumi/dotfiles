import QtQuick
import Quickshell
import qs.services
import "faces"

// The month on the desktop, small ("2x2") or with its list of entries ("full"). Its state and entries:
// services/CalendarCardService.qml.
//   qs -c mizu ipc call calendarcard toggle | toggleSize | add <title> <date> <time> <event|deadline> | resetPosition
DeskCard {
    id: root
    widgetId: "calendarcard"
    service: CalendarCardService
    typing: true
    deep: true
    cardWidth: 392
    cardHeight: CalendarCardService.small ? 316 : (316 + (root.faceItem ? root.faceItem.belowHeight : 112))
    firstX: 72; firstY: 544
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Minutes }
    face: CalendarFace { today: clock.date; small: CalendarCardService.small }
}
