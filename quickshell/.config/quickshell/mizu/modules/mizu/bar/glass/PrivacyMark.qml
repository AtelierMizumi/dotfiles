import QtQuick
import qs.modules.common.glass

// A microphone or the screen is being used right now. It stands beside the right island, so nothing has to keep a place
// for it or move when it comes.
GlassPane {
    id: root
    property bool live: false
    property bool screenLive: false
    width: 34
    height: 34
    radius: 17
    tint: Glass.red
    opacity: root.live ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
    Accessible.role: Accessible.StaticText
    Accessible.name: root.screenLive ? Glass.t("The screen is being shared", "Màn hình đang được chia sẻ") : Glass.t("The microphone is in use", "Micro đang được dùng")
    GlassIcon { anchors.centerIn: parent; name: root.screenLive ? "screen_share" : "mic" }
}
