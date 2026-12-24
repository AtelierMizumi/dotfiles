import QtQuick
import Quickshell
import qs.services
import "faces"

// A framed picture, another one every day; a click brings the next. Its folder: settings "widgets.photoFolder" ("" = the
// wallpapers'). Its state: services/DecorService.qml.
DeskCard {
    id: root
    widgetId: "photo"
    service: DecorService.photo
    cardWidth: 392
    cardHeight: 248
    firstX: 1456; firstY: 92
    SystemClock { id: clock; enabled: root.live; precision: SystemClock.Hours }
    onTapped: DecorService.skip()
    face: PhotoFace {
        now: clock.date
        folder: SettingsService.get("widgets.photoFolder") || WallpaperService.directory
        skipped: DecorService.skipped
        texel: root.uiScale * (root.screen ? root.screen.devicePixelRatio : 1)
    }
}
