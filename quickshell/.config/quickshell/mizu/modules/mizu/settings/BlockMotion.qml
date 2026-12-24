import QtQuick
import qs.modules.common.glass

// Something to press, pull and let go of at the chosen bounce. It changes nothing.
Item {
    id: root
    implicitHeight: 150
    GlassText { x: 48; y: 10; text: Glass.t("Try it", "Thử ngay"); size: Glass.textSmall; soft: true }
    property bool on: true
    GlassToggle { x: 40; y: 44; icon: "favorite"; on: root.on; onTapped: root.on = !root.on }
    GlassSlider { id: slider; x: 170; y: 58; width: 300; property real at: 60; icon: "volume_up"; value: at; caption: Math.round(shownValue) + "%"; onMoved: to => at = to }

    // A tile that wants to stay where it is.
    Rectangle {
        id: tile
        readonly property int homeX: 640
        x: homeX; y: 44
        width: 150; height: 78; radius: 26
        color: hold.pressed ? Glass.fillHover : Glass.fill
        GlassText { anchors.centerIn: parent; text: Glass.t("Drag me", "Kéo tôi"); strong: true }
        MouseArea {
            id: hold
            property point from
            anchors.fill: parent
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => { backX.stop(); backY.stop(); from = mapToItem(root, mouse.x, mouse.y) }
            onPositionChanged: mouse => {
                const p = mapToItem(root, mouse.x, mouse.y)
                tile.x = Glass.pull(tile.homeX + p.x - from.x, tile.homeX, tile.homeX, 90)
                tile.y = Glass.pull(44 + p.y - from.y, 44, 44, 40)
            }
            onReleased: { backX.start(); backY.start() }
            onCanceled: { backX.start(); backY.start() }
        }
        NumberAnimation { id: backX; target: tile; property: "x"; to: tile.homeX; duration: Glass.reduced ? 0 : Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.bounce }
        NumberAnimation { id: backY; target: tile; property: "y"; to: 44; duration: Glass.reduced ? 0 : Glass.bounceMs; easing.type: Easing.OutBack; easing.overshoot: Glass.bounce }
    }
}
