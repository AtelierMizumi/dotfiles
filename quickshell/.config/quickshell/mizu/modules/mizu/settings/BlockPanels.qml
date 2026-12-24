import QtQuick
import Quickshell
import qs.modules.common.glass
import qs.modules.mizu.oneplus
import "../oneplus/panels"

// The phone's own side panels, side by side: the same lists and keys as when a tile is held.
Item {
    id: root
    required property var phone
    property var panels: []
    implicitHeight: 620

    readonly property var known: ({ wifi: wifi, bluetooth: bluetooth, vpn: vpn, sound: sound, mic: mic })
    QtObject {
        id: side
        readonly property var area: ({ x: 0, y: 0, width: 356, height: 600 })
        function copy(text) { Quickshell.clipboardText = text }
        function hide() { }
    }
    Component { id: wifi; WifiPanel { phone: root.phone; side: side } }
    Component { id: bluetooth; BluetoothPanel { phone: root.phone; side: side } }
    Component { id: vpn; VpnPanel { phone: root.phone; side: side } }
    Component { id: sound; SoundPanel { phone: root.phone; side: side } }
    Component { id: mic; MicPanel { phone: root.phone; side: side } }

    Row {
        spacing: 16
        Repeater {
            model: root.panels
            Rectangle {
                id: card
                required property string modelData
                width: 356
                height: 612
                radius: 26
                color: Glass.fill
                clip: true
                GlassText { x: 20; y: 16; width: 316 - keys.width - 8; height: 36; verticalAlignment: Text.AlignVCenter; text: body.item ? body.item.title : ""; size: Glass.textTitle; strong: true }
                Row {
                    id: keys
                    anchors { right: parent.right; rightMargin: 14 }
                    y: 14
                    spacing: 6
                    Repeater {
                        model: body.item ? body.item.keys : []
                        OneKey {
                            required property var modelData
                            width: 40; height: 40
                            icon: modelData.icon
                            name: modelData.name
                            on: modelData.on ? modelData.on() : false
                            onTapped: modelData.run()
                        }
                    }
                }
                Loader { id: body; x: 20; y: 66; width: 316; sourceComponent: root.known[card.modelData] }
            }
        }
    }
}
