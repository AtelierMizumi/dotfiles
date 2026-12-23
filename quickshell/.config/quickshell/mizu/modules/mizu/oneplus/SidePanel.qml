import QtQuick
import Quickshell
import qs.modules.common.glass
import "panels"
import "../../common/glass/GrowMath.js" as GrowMath

// Everything that floats beside the phone: a panel that grows out of the tile that was held, to the left of the phone and
// level with that tile. Holding another tile sends it there; holding the same one, Escape or its key puts it back.
//
//   phone.win.side.show("vpn", tile)      phone.win.side.hide()
Item {
    id: root

    required property var phone
    required property real rightEdge       // the panel's right edge
    required property var area             // { x, y, width, height } it stays in
    // Named here and not loaded by a path: Quickshell only knows the files that something imports, and a path fails silently.
    readonly property var pages: ({ vpn: vpnPage, eq: eqPage, mic: micPage, screens: screensPage, game: gamePage, typing: typingPage, quiet: quietPage, eyes: eyesPage, capture: capturePage, l2d: l2dPage, waydroid: waydroidPage, phone: phonePage, wifi: wifiPage, bluetooth: bluetoothPage })

    readonly property alias pane: grow.pane
    readonly property alias shown: grow.shown
    property string openId: ""             // the tile whose panel is open; it waits, dimmed
    property int openSeq: 0
    property var next: ({ id: "", how: ({}) })

    function show(id, tile, how) {
        if (!(id in pages) || !tile)
            return
        if (id === openId) {
            hide()
            return
        }
        // The place of the tile, kept: when the phone goes away the panel still knows where it came from.
        const face = tile.face ?? tile, a = face.mapToItem(root, 0, 0), b = face.mapToItem(root, face.width, face.height)
        seat.x = a.x
        seat.y = a.y
        seat.width = b.x - a.x
        seat.height = b.y - a.y
        next = { id: id, how: how ?? {} }
        openId = id
        openSeq += 1
        turn = !turn
        grow.openFrom(seat, turn ? one : other, place)
    }
    function place(height) { return GrowMath.beside(seat, 356, height, root.area, root.rightEdge) }
    function refit() { if (openId !== "") grow.refit(place) }
    Timer { id: refitLater; interval: 0; onTriggered: root.refit() }
    function hide() {
        if (openId === "")
            return
        openId = ""
        grow.close()
        phone.win.listen()                 // the search field has the keyboard again
    }
    function copy(text) { Quickshell.clipboardText = text }

    Item { id: seat }

    GrowPanel { id: grow; anchors.fill: parent; fromRight: true }

    // Two of the same, taken in turns: a Loader does not build the one it already has again.
    property bool turn: false
    Component { id: one; Sheet { } }
    Component { id: other; Sheet { } }

    component Sheet: Item {
        id: sheet
        readonly property var page: body.item
        property int seq: 0
        implicitWidth: 356
        implicitHeight: 66 + (page ? page.implicitHeight : 0) + 20
        onImplicitHeightChanged: if (root.openId !== "" && seq === root.openSeq) refitLater.restart()

        // The new content must not show for a moment before GrowPanel fades it in.
        opacity: 0
        SequentialAnimation on opacity {
            PauseAnimation { duration: 90 }
            NumberAnimation { to: 1; duration: Glass.fadeMs }
        }

        GlassText {
            x: 20
            y: 20
            width: 316 - keys.width - 8
            height: 36
            verticalAlignment: Text.AlignVCenter
            text: sheet.page ? sheet.page.title : ""
            size: Glass.textTitle
            strong: true
        }
        Row {
            id: keys
            x: 336 - width
            y: 20
            spacing: 8
            Repeater {
                model: sheet.page ? sheet.page.keys : []
                OneKey {
                    required property var modelData
                    objectName: "key:" + modelData.icon
                    width: 36
                    height: 36
                    size: 20
                    icon: modelData.icon
                    name: modelData.name
                    on: modelData.on ? modelData.on() : false
                    onTapped: modelData.run()
                }
            }
            OneKey { objectName: "key:close"; width: 36; height: 36; size: 20; icon: "close"; name: OneLook.t("Close", "Đóng"); onTapped: root.hide() }
        }
        Loader { id: body; x: 20; y: 66; width: 316; sourceComponent: sheet.its }
        property Component its: null
        Component.onCompleted: {
            seq = root.openSeq
            its = root.pages[root.next.id]        // this one's own: the next panel does not change it
        }
    }

    Component { id: vpnPage; VpnPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: eqPage; SoundPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: micPage; MicPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: screensPage; ScreensPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: gamePage; GamePanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: typingPage; TypingPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: quietPage; QuietPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: eyesPage; EyesPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: capturePage; CapturePanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: l2dPage; Live2dPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: waydroidPage; WaydroidPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: phonePage; PhonePanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: wifiPage; WifiPanel { phone: root.phone; side: root; how: root.next.how } }
    Component { id: bluetoothPage; BluetoothPanel { phone: root.phone; side: root; how: root.next.how } }
}
