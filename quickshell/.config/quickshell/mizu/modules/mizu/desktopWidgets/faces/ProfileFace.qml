import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.glass
import qs.modules.common.widgets

// Whose machine this is, how long it has been on, and how much of the day is gone. A click on the picture picks another one:
// it is the phone's avatar too (PanelImages).
Item {
    id: root
    required property date now
    property bool live: true
    property real texel: 2                       // picture pixels per pixel of the face
    readonly property string userName: Quickshell.env("USER") || "user"
    readonly property string shell: (Quickshell.env("SHELL") || "sh").split("/").pop()
    readonly property string desk: Quickshell.env("XDG_CURRENT_DESKTOP") || "Wayland"
    property string host: ""
    property real upFor: -1                      // seconds
    readonly property real gone: (root.now.getHours() * 60 + root.now.getMinutes()) / 1440

    readonly property string upText: {
        if (root.upFor < 0)
            return "–"
        const m = Math.floor(root.upFor / 60), h = Math.floor(m / 60), d = Math.floor(h / 24)
        if (d > 0)
            return d + Glass.t(" d ", " ngày ") + h % 24 + Glass.t(" h", " giờ")
        return (h > 0 ? h + Glass.t(" h ", " giờ ") : "") + m % 60 + Glass.t(" min", " phút")
    }

    Process {
        running: true
        command: ["uname", "-n"]
        stdout: StdioCollector { onStreamFinished: root.host = text.trim() }
    }
    FileView {
        id: uptime
        path: "/proc/uptime"
        onLoaded: { const s = parseFloat(text()); if (isFinite(s)) root.upFor = s }
    }
    // With the clock, once a minute, and only while the card is there.
    onNowChanged: if (root.live) uptime.reload()

    Item {
        id: photo
        x: 24; y: 22
        width: 68; height: 68
        Rectangle {
            anchors.fill: parent
            radius: 34
            color: press.containsMouse ? Glass.fillHover : Glass.fill
            visible: picture.status !== Image.Ready
            GlassText { anchors.centerIn: parent; text: root.userName.charAt(0).toUpperCase(); size: 30; strong: true }
        }
        FramedImage {
            id: picture
            anchors.fill: parent
            source: PanelImages.avatar
            framing: PanelImages.framingFor("avatar")
            clipped: false
            decodeScale: root.texel
            visible: status === Image.Ready
            layer.enabled: visible
            layer.smooth: true
            layer.textureSize: Qt.size(Math.ceil(68 * root.texel), Math.ceil(68 * root.texel))
            layer.effect: MultiEffect { maskEnabled: true; maskSource: disc; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        }
        Item {
            id: disc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.ceil(68 * root.texel), Math.ceil(68 * root.texel))
            Rectangle { anchors.fill: parent; radius: 34; color: "black" }
        }
        FocusMark { shown: press.activeFocus; radius: 38 }
        PressArea {
            id: press
            anchors.fill: parent
            holds: false
            cursorShape: Qt.PointingHandCursor
            onTapped: PanelImages.pick("avatar")
            Accessible.role: Accessible.Button
            Accessible.name: Glass.t("Choose another picture", "Chọn ảnh khác")
        }
    }
    GlassText { x: 110; y: 30; width: parent.width - 134; text: root.userName; size: Glass.textTitle + 3; strong: true }
    GlassText { x: 110; y: 61; width: parent.width - 134; text: [root.host, root.desk, root.shell].filter(t => t !== "").join(", "); soft: true }

    GlassText { x: 24; y: 111; width: 190; text: Glass.t("On for ", "Đã bật ") + root.upText; size: Glass.textSmall; soft: true; digits: true }
    GlassText {
        anchors { right: parent.right; rightMargin: 24 }
        y: 111; width: 150
        horizontalAlignment: Text.AlignRight
        text: Math.floor(root.gone * 100) + Glass.t("% of the day gone", "% ngày đã qua")
        size: Glass.textSmall; soft: true; digits: true
    }
    Rectangle {
        x: 24; y: 139
        width: parent.width - 48; height: 8; radius: 4
        color: Glass.track
        Rectangle { width: Math.max(8, Math.round(parent.width * root.gone)); height: 8; radius: 4; color: Glass.active }
    }
}
