import QtQuick
import Quickshell
import qs.services
import "faces"

// The time on the desktop. A double click changes between 12 and 24 hours. Its state: services/ClockService.qml.
//   qs -c mizu ipc call clock toggle | toggleFormat | resetPosition
DeskCard {
    id: root
    widgetId: "clock"
    service: ClockService
    glass: false
    cardWidth: 4 * 104 + 52
    cardHeight: 212
    firstX: 60; firstY: 84
    onDoubleTapped: ClockService.toggleFormat()
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Minutes }
    face: ClockFace { now: clock.date }
}
