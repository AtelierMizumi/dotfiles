import QtQuick
import qs.services
import qs.modules.common.glass
import "../oneplus/TileCatalog.js" as C

// The control centre's tiles in their order. A tap shows or hides one, a drag moves it; the hidden ones stand at the end.
Item {
    id: root
    readonly property var saved: SettingsService.get("control.tiles")
    readonly property var all: C.ids()
    readonly property var shown: C.order(saved, all)
    readonly property var hidden: C.hidden(saved, all)
    readonly property var line: shown.concat(hidden)
    readonly property int pitch: Math.floor((width - 26) / 6)
    implicitHeight: Math.ceil(line.length / 6) * 112 + 40

    function keep(list) { SettingsService.set("control.tiles", list) }
    function placeAt(x, y) { return Math.max(0, Math.min(root.shown.length - 1, Math.floor(y / 112) * 6 + Math.max(0, Math.min(5, Math.floor((x - 13) / root.pitch))))) }

    GlassText { x: 48; y: 8; text: Glass.t("Control centre tiles: tap to show or hide, drag to move", "Ô trong trung tâm điều khiển: bấm để hiện hoặc ẩn, kéo để đổi chỗ"); size: Glass.textSmall; soft: true }
    Item {
        id: field
        y: 36
        width: parent.width; height: parent.height - y
        Repeater {
            model: root.all                     // by name, so that a drag survives the new order
            Item {
                id: cell
                required property string modelData
                readonly property var tile: C.tile(modelData)
                readonly property int index: root.line.indexOf(modelData)
                readonly property bool on: root.shown.includes(modelData)
                readonly property real homeX: 13 + (index % 6) * root.pitch
                readonly property real homeY: Math.floor(index / 6) * 112
                property real dx: 0
                property real dy: 0
                x: homeX + dx; y: homeY + dy
                z: hold.moving ? 2 : 0
                width: root.pitch; height: 104
                Behavior on x { enabled: !hold.moving && !Glass.reduced; NumberAnimation { duration: Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.overshoot } }
                Behavior on y { enabled: !hold.moving && !Glass.reduced; NumberAnimation { duration: Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.overshoot } }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 62; height: 62; radius: 31
                    color: cell.on ? Glass.active : Glass.fill
                    scale: hold.pressed && !hold.moving ? Glass.pressed : 1
                    Behavior on scale { Bounce { down: hold.pressed } }
                    Behavior on color { ColorAnimation { duration: Glass.fadeMs } }
                    GlassIcon { anchors.centerIn: parent; name: cell.tile.icon; size: 26; color: cell.on ? Glass.blue : Glass.ink }
                    FocusMark { shown: hold.activeFocus; radius: 35 }
                }
                GlassText { y: 70; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Glass.t(cell.tile.en, cell.tile.vi); size: Glass.textSmall; soft: !cell.on }
                MouseArea {
                    id: hold
                    property point from
                    property bool moving: false
                    anchors.fill: parent
                    preventStealing: true
                    activeFocusOnTab: true
                    cursorShape: moving ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    function flip() { root.keep(cell.on ? C.hide(root.saved, cell.modelData) : C.show(root.saved, cell.modelData)) }
                    function end() { moving = false; cell.dx = 0; cell.dy = 0 }
                    onPressed: mouse => from = mapToItem(field, mouse.x, mouse.y)
                    onPositionChanged: mouse => {
                        const p = mapToItem(field, mouse.x, mouse.y)
                        if (cell.on && (moving || Math.abs(p.x - from.x) + Math.abs(p.y - from.y) > 8)) {
                            moving = true
                            cell.dx = p.x - from.x
                            cell.dy = p.y - from.y
                        }
                    }
                    onReleased: mouse => {
                        const p = mapToItem(field, mouse.x, mouse.y), moved = moving
                        end()
                        if (moved)
                            root.keep(C.move(root.saved, cell.modelData, root.placeAt(p.x, p.y), root.all))
                        else if (containsMouse || mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height)
                            flip()
                    }
                    onCanceled: end()
                    Keys.onSpacePressed: flip()
                    Keys.onReturnPressed: flip()
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: Glass.t(cell.tile.en, cell.tile.vi)
                    Accessible.checked: cell.on
                }
            }
        }
    }
}
