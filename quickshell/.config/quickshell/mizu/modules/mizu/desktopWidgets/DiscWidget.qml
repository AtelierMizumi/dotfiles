import QtQuick
import qs.services
import "faces"

// What is playing, as a record. A click plays or pauses. Its state: services/DecorService.qml.
DeskCard {
    id: root
    widgetId: "disc"
    service: DecorService.disc
    cardWidth: 392
    cardHeight: 176
    firstX: 1456; firstY: 356
    MediaSource { id: tunes }
    onTapped: tunes.togglePlaying()
    face: DiscFace { media: tunes; live: root.live }
}
