import QtQuick
import Quickshell
import qs.services
import "faces"

// What today holds: the next entry of the calendar, then the tasks. The tasks and the card's place: services/TodoService.qml.
//   qs -c mizu ipc call todo toggle | toggleSize | size 2x2|full | resetPosition
DeskCard {
    id: root
    widgetId: "todo"
    service: TodoService
    typing: true
    deep: true
    cardWidth: 392
    cardHeight: TodoService.small ? 196 : 464
    firstX: 488; firstY: 352
    onTapped: root.card.forceActiveFocus()         // a click beside a field leaves it
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Minutes }
    face: TodayFace { now: clock.date; small: TodoService.small }
}
