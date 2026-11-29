import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import "NetworkRate.js" as Rate
import "../../../services/NetworkHistory.js" as History

Item {
    id: root
    readonly property var mt: Theme.of(QsWindow.window)
    property var samples: []
    property real downloadBps: 0
    property real uploadBps: 0
    readonly property real peak: History.peak(samples)
    implicitHeight: 130
    height: implicitHeight

    onSamplesChanged: graph.requestPaint()
    onWidthChanged: graph.requestPaint()
    onMtChanged: graph.requestPaint()

    SectionTab { id: heading; text: "Network" }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: heading.verticalCenter
        spacing: 10
        Text {
            text: "↓ " + Rate.format(root.downloadBps)
            color: mt.accentMint
            font.family: mt.fontFamily
            font.pixelSize: 11
            font.weight: Font.ExtraBold
        }
        Text {
            text: "↑ " + Rate.format(root.uploadBps)
            color: mt.warning
            font.family: mt.fontFamily
            font.pixelSize: 11
            font.weight: Font.ExtraBold
        }
    }

    Rectangle {
        anchors.top: heading.bottom
        anchors.topMargin: 8
        width: parent.width
        height: 94
        radius: 18
        color: Qt.rgba(mt.colBorder.r, mt.colBorder.g, mt.colBorder.b, 0.28)
        border.width: 2
        border.color: mt.line

        Canvas {
            id: graph
            anchors.fill: parent
            anchors.margins: 10
            anchors.bottomMargin: 20
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const w = width, h = height
                ctx.strokeStyle = Qt.rgba(root.mt.line.r, root.mt.line.g, root.mt.line.b, 0.35)
                ctx.lineWidth = 1
                for (let i = 0; i < 3; i++) {
                    const y = i * h / 2
                    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke()
                }
                function line(key, color) {
                    if (root.samples.length < 2) return
                    ctx.beginPath()
                    for (let i = 0; i < root.samples.length; i++) {
                        const x = w * (60 - root.samples.length + i) / 59
                        const y = h - h * root.samples[i][key] / root.peak
                        if (i === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                    }
                    ctx.strokeStyle = color
                    ctx.lineWidth = 2
                    ctx.lineJoin = "round"
                    ctx.stroke()
                }
                line("down", root.mt.accentMint)
                line("up", root.mt.warning)
            }
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            text: "60 s"
            color: mt.inkSub
            font.family: mt.fontFamily
            font.pixelSize: 9
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            text: "max " + Rate.format(root.peak)
            color: mt.inkSub
            font.family: mt.fontFamily
            font.pixelSize: 9
        }
    }
}
