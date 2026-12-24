import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import qs.modules.common.glass
import "SkyMath.js" as S

// One picture out of a folder, on a thin frame of glass.
Item {
    id: root
    required property date now
    property string folder: ""
    property int skipped: 0
    property real texel: 1
    property var files: []
    property bool listed: false
    readonly property int at: S.pick(root.files.length, S.day(root.now), root.skipped)

    onFolderChanged: Qt.callLater(root.list)
    Component.onCompleted: root.list()
    function list() {
        if (root.folder !== "")
            finder.exec(["find", "-L", root.folder, "-maxdepth", "2", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-print"])
    }
    Process {
        id: finder
        stdout: StdioCollector { onStreamFinished: { root.files = text.split("\n").filter(f => f !== "").sort(); root.listed = true } }
    }

    ClippingRectangle {
        anchors { fill: parent; margins: 8 }
        radius: 30
        color: Glass.fill
        Image {
            anchors.fill: parent
            source: root.at >= 0 ? "file://" + root.files[root.at].split("/").map(encodeURIComponent).join("/") : ""
            sourceSize { width: Math.ceil(376 * root.texel); height: Math.ceil(232 * root.texel) }
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }
        GlassText { anchors.centerIn: parent; visible: root.listed && root.at < 0; text: Glass.t("No pictures in this folder", "Thư mục này chưa có ảnh"); soft: true }
    }
}
