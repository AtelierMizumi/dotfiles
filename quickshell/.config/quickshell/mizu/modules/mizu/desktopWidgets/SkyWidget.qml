import QtQuick
import Quickshell
import qs.services
import "faces"

// How far the sun is on its way, and when it sets or rises. Its state: services/DecorService.qml.
DeskCard {
    id: root
    widgetId: "sky"
    service: DecorService.sky
    cardWidth: 392
    cardHeight: 176
    firstX: 1456; firstY: 548
    WeatherSource { id: reading; polling: root.live }
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Minutes }
    onDoubleTapped: reading.refresh()
    face: SkyFace { now: clock.date; rise: reading.sunriseText; set: reading.sunsetText; asking: reading.loading }
}
