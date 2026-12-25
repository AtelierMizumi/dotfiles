import QtQuick
import qs.services
import "faces"

// The words of the song that plays, on the desktop while there is a player. A right click shifts them for this song.
// Where the words come from and what is remembered: services/LyricsService.qml.
//   qs -c mizu ipc call lyrics toggle | nudge <ms> | words <on> | resetPosition
DeskCard {
    id: root
    widgetId: "lyrics"
    service: LyricsService
    glass: false
    wanted: clock.present
    cardWidth: 860
    cardHeight: 232
    firstX: Math.round((root.roomW - 860) / 2)
    firstY: root.roomH - 232 - 46
    onMenuWanted: root.faceItem.tools = !root.faceItem.tools
    LyricsClock { id: clock; wanted: LyricsService.shown && LyricsService.loaded }
    face: LyricsFace { clock: root.song }
    readonly property alias song: clock
}
