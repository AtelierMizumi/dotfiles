import QtQuick
import qs.modules.common.glass

// Shared glass card for desktop widgets (Clock, Weather, Calendar, Today, Profile).
// Single-pass GlassPane shader: continuous anti-aliased corners and soft rim, zero hard offset shadows.
Item {
    id: root

    property real cornerRadius: Glass.radiusCard

    GlassPane {
        anchors.fill: parent
        radius: root.cornerRadius
        tint: Qt.alpha(Glass.base, Glass.deepAlpha)
    }
}
