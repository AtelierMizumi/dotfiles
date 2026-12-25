import QtQuick
import QtQuick.Effects
import qs.modules.common.glass

// What letters without a card need behind them: a cloud of the wallpaper's own dark. It has no edge to see, is stronger on a
// bright picture, and is drawn once.
Item {
    id: root
    property real least: 0.20
    readonly property real help: Math.max(0, Math.min(1, (Glass.wallLightness - 20) / 40))
    Rectangle { id: shape; anchors.fill: parent; radius: Math.min(width, height) / 2; color: Glass.base; visible: false }
    MultiEffect {
        anchors.fill: shape
        source: shape
        autoPaddingEnabled: true
        blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.6
        opacity: root.least + 0.45 * root.help
    }
}
