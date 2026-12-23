import QtQuick
import qs.services
import "faces"

// The weather on the desktop: now, the one thing worth knowing, and the next hours. A double click asks for it again.
// Its state: services/WeatherCardService.qml. The place and the unit: settings "weather.location", "weather.fahrenheit".
//   qs -c mizu ipc call weathercard toggle | refresh | resetPosition
DeskCard {
    id: root
    widgetId: "weathercard"
    service: WeatherCardService
    cardWidth: 392
    cardHeight: 176
    firstX: 72; firstY: 352
    function refresh(): void { reading.refresh() }
    onDoubleTapped: root.refresh()
    WeatherSource { id: reading; polling: root.live }
    face: WeatherFace { source: reading }
}
