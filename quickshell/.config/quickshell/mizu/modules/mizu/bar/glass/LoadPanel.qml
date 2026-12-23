import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass
import "../../../common/glass/SlotText.js" as T

// What the machine is doing: three filled blocks, a minute of network, the busiest programs. The rows are always five, so
// the panel keeps its height whatever runs.
Item {
    id: root
    required property var bar
    readonly property var figures: root.bar.data_
    readonly property bool comma: SettingsService.get("system.language") !== "en"
    implicitHeight: 470

    TopProcesses { id: busiest; wanted: root.visible }
    function prepare() { root.asked = "" }

    component Words: Column {
        property var of
        property color ink: Glass.ink
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 13 }
        Slot { anchors.horizontalCenter: parent.horizontalCenter; widest: "100%"; text: parent.of.known ? T.percent(parent.of.percent) : "?"; align: Text.AlignHCenter; size: 21; strong: true; ink: parent.ink }
        GlassText { anchors.horizontalCenter: parent.horizontalCenter; text: parent.of.label; size: Glass.textSmall; strong: true; color: parent.ink }
    }
    component Block: Item {
        id: block
        property string label: ""
        property int percent: 0
        property bool known: true
        width: (root.width - 36 - 24) / 3
        height: 116

        GlassPane { anchors.fill: parent; radius: 32; continuous: false; tint: Glass.fill }
        Words { of: block }
        // The same words in dark ink, on the white part only.
        ClippingRectangle {
            anchors.fill: parent
            radius: 32
            color: "transparent"
            Item {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: block.known ? Math.round(block.height * Math.max(0, Math.min(100, block.percent)) / 100) : 0
                clip: true
                Rectangle { anchors.fill: parent; color: Glass.active }
                Item { width: parent.width; height: block.height; anchors.bottom: parent.bottom; Words { of: block; ink: Glass.activeInk } }
            }
        }
    }

    Row {
        x: 18; y: 8
        spacing: 12
        Block { label: "CPU"; percent: root.figures.cpu }
        Block { label: "RAM"; percent: root.figures.mem }
        Block { label: "GPU"; percent: busiest.gpuPercent; known: busiest.gpuKnown }
    }

    // ===== a minute of network =====
    Item {
        id: graph
        x: 18; y: 138
        width: parent.width - 36
        height: 54
        readonly property var samples: root.bar.networkSource.networkHistory
        readonly property real peak: Math.max(65536, ...samples.map(s => Math.max(s.down, s.up)))
        function points(key) {
            const n = samples.length
            return n < 2 ? [Qt.point(0, height - 1), Qt.point(width, height - 1)]
                : samples.map((s, i) => Qt.point(width * (60 - n + i) / 59, height - 1 - (height - 3) * s[key] / peak))
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Glass.switchOn; strokeWidth: 2; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: graph.points("up") } }
            ShapePath { strokeColor: Glass.ink; strokeWidth: 2; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathPolyline { path: graph.points("down") } }
        }
    }
    component Rate: Row {
        property string label: ""
        property color dot: Glass.ink
        property real bps: 0
        readonly property var shown: T.rate(bps, root.comma)
        spacing: 6
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: parent.dot }
        GlassText { text: parent.label; size: Glass.textSmall; soft: true }
        Slot { widest: "99,9 MB/s"; text: parent.shown.value + " " + parent.shown.unit; size: Glass.textSmall }
    }
    Rate { x: 18; y: 200; label: Glass.t("Down", "Tải xuống"); bps: root.figures.down }
    Rate { anchors { right: parent.right; rightMargin: 18 } y: 200; label: Glass.t("Up", "Tải lên"); dot: Glass.switchOn; bps: root.figures.up }

    // ===== the busiest programs =====
    property string asked: ""              // the one whose row asks "really?"
    Timer { id: forget; interval: 5000; onTriggered: root.asked = "" }
    Repeater {
        model: 5
        Item {
            id: row
            required property int index
            readonly property var program: busiest.programs[index] ?? null
            readonly property string label: program ? busiest.label(program) : ""
            readonly property bool asking: program !== null && root.asked === program.name
            readonly property bool can: program !== null && busiest.closable(program)
            x: 10; y: 230 + index * 44
            width: root.width - 20
            height: 44

            Rectangle { anchors.fill: parent; radius: Glass.radiusRow; color: row.asking ? Qt.alpha(Glass.red, 0.34) : "transparent"; Behavior on color { ColorAnimation { duration: Glass.fadeMs } } }
            Slot {
                anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 132; verticalCenter: parent.verticalCenter }
                text: row.program === null ? "" : (row.asking
                    ? Glass.t("Close " + row.label + "? Unsaved work may be lost", "Đóng " + row.label + "? Có thể mất việc chưa lưu") : row.label)
                strong: true
            }
            Slot {
                visible: !row.asking
                anchors { right: parent.right; rightMargin: 58; verticalCenter: parent.verticalCenter }
                widest: "1999%"
                text: row.program ? row.program.percent + "%" : ""
                align: Text.AlignRight
            }
            HeadButton {
                visible: row.asking
                anchors { right: parent.right; rightMargin: 52 }
                width: 64
                name: Glass.t("Close it", "Đóng")
                lit: true
                onTapped: { busiest.close(row.program); root.asked = "" }
                GlassText { anchors.centerIn: parent; text: Glass.t("Close", "Đóng"); strong: true }
            }
            HeadButton {
                visible: row.can
                anchors { right: parent.right; rightMargin: 8 }
                width: 32
                name: row.asking ? Glass.t("Keep it", "Để yên") : Glass.t("Close " + row.label, "Đóng " + row.label)
                onTapped: { root.asked = row.asking ? "" : row.program.name; forget.restart() }
                GlassIcon { anchors.centerIn: parent; name: row.asking ? "undo" : "close" }
            }
        }
    }
}
