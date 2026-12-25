import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common.glass
import "../../../common/glass/SlotText.js" as T
import "BarGlyphs.js" as Glyphs

// System load panel: three compact telemetry cards (CPU, RAM, GPU), optional laptop battery strip, a scaled 60s network
// card, and the five busiest user programs with a CPU | RAM switch. Heights are fixed while open so nothing jumps.
Item {
    id: root
    required property var bar
    readonly property var figures: root.bar.data_
    readonly property var res: root.bar.resourceSource
    readonly property var bat: root.bar.batterySource
    readonly property bool comma: SettingsService.get("system.language") !== "en"
    readonly property bool hasBattery: root.bat.available
    readonly property int afterHwY: root.hasBattery ? 144 : 102
    readonly property real maxMemBytes: {
        let m = 1
        for (const p of busiest.programsMem)
            if (p.rssBytes > m) m = p.rssBytes
        return m
    }
    readonly property string ramDetail: {
        if (root.res.memUsedLabel === "--" || root.res.memTotalLabel === "--")
            return ""
        const used = root.comma ? root.res.memUsedLabel.replace(".", ",") : root.res.memUsedLabel
        const total = Math.round(Number(root.res.memTotalLabel))
        return used + "/" + total + "G"
    }
    readonly property string batteryStatus: {
        if (!root.bat.available) return ""
        let label = ""
        if (root.bat.percentage >= 100 && root.bat.isPluggedIn)
            label = Glass.t("Fully charged", "Đầy pin")
        else if (root.bat.isCharging)
            label = Glass.t("Charging", "Đang sạc")
        else if (root.bat.isPluggedIn)
            label = Glass.t("Plugged in", "Cắm sạc")
        else
            label = Glass.t("On battery", "Dùng pin")
        return root.bat.timeRemaining !== "" ? label + " · " + root.bat.timeRemaining : label
    }
    implicitHeight: root.afterHwY + 124 + 34 + 5 * 42 + 12

    TopProcesses { id: busiest; wanted: root.visible }
    function prepare() {
        root.asked = ""
        busiest.sortBy = "cpu"
    }

    // ===== Tier 1: compact hardware cards =====
    Row {
        id: cardsRow
        x: 16; y: 10
        spacing: 10
        readonly property var specs: [
            { label: "CPU", percent: root.figures.cpu, known: true, detail: busiest.cpuTempKnown ? busiest.cpuTempC + "°C" : "", detailWarn: busiest.cpuTempC >= 80, hot: root.figures.cpu >= 85 },
            { label: "RAM", percent: root.figures.mem, known: true, detail: root.ramDetail, detailWarn: false, hot: root.figures.mem >= 85 },
            { label: "GPU", percent: busiest.gpuPercent, known: busiest.gpuKnown, detail: busiest.gpuKnown ? "iGPU" : "", detailWarn: false, hot: busiest.gpuPercent >= 85 }
        ]
        Repeater {
            model: 3
            Item {
                id: card
                required property int index
                readonly property var spec: cardsRow.specs[index]
                width: Math.floor((root.width - 32 - 20) / 3)
                height: 82

                GlassPane { anchors.fill: parent; radius: 22; tint: Glass.fill }
                Item {
                    x: 13; y: 11
                    width: parent.width - 26
                    height: 18
                    GlassText {
                        id: cardLabel
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: card.spec.label
                        size: Glass.textSmall
                        strong: true
                        soft: true
                    }
                    GlassText {
                        anchors { left: cardLabel.right; leftMargin: 6; right: parent.right; verticalCenter: parent.verticalCenter }
                        horizontalAlignment: Text.AlignRight
                        text: card.spec.detail
                        size: 12
                        digits: true
                        color: card.spec.detailWarn ? Glass.warnInk : Glass.inkSoft
                    }
                }
                Slot {
                    x: 13; y: 31
                    widest: "100%"
                    text: card.spec.known ? T.percent(card.spec.percent) : "—"
                    size: 24
                    strong: true
                    ink: card.spec.hot ? Glass.warnInk : Glass.ink
                }
                Item {
                    x: 13
                    anchors { bottom: parent.bottom; bottomMargin: 12 }
                    width: parent.width - 26
                    height: 5
                    Rectangle { anchors.fill: parent; radius: 2.5; color: Glass.track }
                    Rectangle {
                        height: parent.height
                        radius: 2.5
                        width: card.spec.known ? Math.round(parent.width * Math.max(0, Math.min(100, card.spec.percent)) / 100) : 0
                        color: card.spec.hot ? Glass.red : Glass.active
                    }
                }
            }
        }
    }

    // ===== Tier 1b: battery status strip (laptops only) =====
    Rectangle {
        visible: root.hasBattery
        x: 16; y: 100
        width: root.width - 32
        height: 34
        radius: 17
        color: Glass.fill

        Row {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            GlassIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: Glyphs.battery(root.bat.percentage, root.bat.isCharging)
                size: 18
                color: root.bat.isLow ? Glass.warnInk : (root.bat.isCharging ? Glass.marks[1] : Glass.ink)
            }
            GlassText {
                anchors.verticalCenter: parent.verticalCenter
                text: Glass.t("Battery", "Pin")
                size: Glass.textSmall
                soft: true
            }
            Slot {
                anchors.verticalCenter: parent.verticalCenter
                widest: "100%"
                text: T.percent(root.bat.percentage)
                size: Glass.textSmall
                strong: true
                ink: root.bat.isLow ? Glass.warnInk : Glass.ink
            }
        }
        GlassText {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            text: root.batteryStatus
            size: Glass.textSmall
            soft: true
            digits: true
        }
    }

    // ===== Tier 2: network card with scale =====
    Item {
        id: netCard
        x: 16; y: root.afterHwY
        width: root.width - 32
        height: 114
        readonly property var samples: root.bar.networkSource.networkHistory
        readonly property real peak: Math.max(65536, ...samples.map(s => Math.max(s.down, s.up)))
        readonly property var peakShown: T.rate(peak, root.comma)
        readonly property var downShown: T.rate(root.figures.down, root.comma)
        readonly property var upShown: T.rate(root.figures.up, root.comma)

        GlassPane { anchors.fill: parent; radius: 22; tint: Glass.fill }

        Item {
            x: 14; y: 11
            width: parent.width - 28
            height: 18
            GlassText {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: Glass.t("Network", "Mạng")
                size: Glass.textSmall
                strong: true
                soft: true
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 12
                Row {
                    spacing: 3
                    GlassIcon { anchors.verticalCenter: parent.verticalCenter; name: "arrow_downward"; size: 14; color: Glass.marks[1] }
                    Slot { anchors.verticalCenter: parent.verticalCenter; widest: "99,9 MB/s"; text: netCard.downShown.value + " " + netCard.downShown.unit; size: Glass.textSmall; strong: true }
                }
                Row {
                    spacing: 3
                    GlassIcon { anchors.verticalCenter: parent.verticalCenter; name: "arrow_upward"; size: 14; color: Glass.switchOn }
                    Slot { anchors.verticalCenter: parent.verticalCenter; widest: "99,9 MB/s"; text: netCard.upShown.value + " " + netCard.upShown.unit; size: Glass.textSmall; soft: true }
                }
            }
        }

        Item {
            id: graph
            x: 14; y: 36
            width: parent.width - 28
            height: 50
            function points(key) {
                const n = netCard.samples.length
                return n < 2 ? [Qt.point(0, height - 1), Qt.point(width, height - 1)]
                    : netCard.samples.map((s, i) => Qt.point(width * (60 - n + i) / 59, height - 1 - (height - 3) * s[key] / netCard.peak))
            }
            function fillPoints(key) {
                const pts = points(key)
                if (pts.length < 2)
                    return []
                return pts.concat([Qt.point(pts[pts.length - 1].x, height), Qt.point(pts[0].x, height)])
            }
            Rectangle { y: 0; width: parent.width; height: 1; color: Qt.alpha(Glass.ink, 0.10) }
            Rectangle { y: Math.round(parent.height / 2); width: parent.width; height: 1; color: Qt.alpha(Glass.ink, 0.10) }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 0
                    fillColor: Qt.alpha(Glass.marks[1], 0.14)
                    PathPolyline { path: graph.fillPoints("down") }
                }
                ShapePath {
                    strokeColor: Glass.switchOn
                    strokeWidth: 1.75
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline { path: graph.points("up") }
                }
                ShapePath {
                    strokeColor: Glass.marks[1]
                    strokeWidth: 2
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline { path: graph.points("down") }
                }
            }
        }

        Item {
            x: 14
            anchors { bottom: parent.bottom; bottomMargin: 8 }
            width: parent.width - 28
            height: 15
            GlassText {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: "60s"
                size: 11
                color: Qt.alpha(Glass.inkSoft, 0.72)
            }
            Slot {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                widest: "Peak 99,9 MB/s"
                align: Text.AlignRight
                size: 11
                ink: Qt.alpha(Glass.inkSoft, 0.72)
                text: Glass.t("Peak ", "Đỉnh ") + netCard.peakShown.value + " " + netCard.peakShown.unit
            }
        }
    }

    // ===== Tier 3: busiest user programs (CPU | RAM) =====
    Item {
        x: 18; y: root.afterHwY + 124
        width: root.width - 36
        height: 28
        GlassText {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: Glass.t("Top apps", "Ứng dụng đang chạy")
            size: Glass.textSmall
            strong: true
            soft: true
        }
        Rectangle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 108; height: 28
            radius: 14
            color: Glass.fill
            Row {
                anchors { fill: parent; margins: 2 }
                Repeater {
                    model: [{ mode: "cpu", label: "CPU" }, { mode: "mem", label: "RAM" }]
                    Item {
                        id: tab
                        required property var modelData
                        objectName: "load:tab:" + modelData.mode
                        readonly property bool active: busiest.sortBy === modelData.mode
                        width: 52; height: 24
                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: tab.active ? Glass.active : (tabPress.containsMouse ? Glass.fillHover : "transparent")
                            Behavior on color { ColorAnimation { duration: Glass.pressMs } }
                        }
                        GlassText {
                            anchors.centerIn: parent
                            text: tab.modelData.label
                            size: 12
                            strong: true
                            color: tab.active ? Glass.activeInk : Glass.inkSoft
                        }
                        PressArea {
                            id: tabPress
                            anchors.fill: parent
                            holds: false
                            cursorShape: Qt.PointingHandCursor
                            onTapped: { busiest.sortBy = tab.modelData.mode; root.asked = "" }
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: tab.modelData.label
                            Accessible.checked: tab.active
                        }
                    }
                }
            }
        }
    }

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
            readonly property real share: {
                if (!program) return 0
                if (busiest.sortBy === "mem")
                    return Math.max(0.03, Math.min(1, (program.rssBytes || 0) / root.maxMemBytes))
                return Math.max(0.03, Math.min(1, (program.percent || 0) / 100))
            }
            readonly property var memShown: program ? T.bytes(program.rssBytes || 0, root.comma) : null
            x: 12; y: root.afterHwY + 158 + index * 42
            width: root.width - 24
            height: 40

            HoverHandler { id: rowHover }
            Rectangle {
                anchors.fill: parent
                radius: Glass.radiusRow
                color: row.asking ? Qt.alpha(Glass.red, 0.34) : (rowHover.hovered && row.program ? Glass.fill : "transparent")
                Behavior on color { ColorAnimation { duration: Glass.fadeMs } }
            }
            Rectangle {
                visible: !row.asking && row.program !== null
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 2; bottomMargin: 2 }
                width: Math.round(parent.width * row.share)
                radius: Glass.radiusRow
                color: Qt.alpha(Glass.ink, 0.06)
            }
            readonly property string iconSource: row.program
                ? Quickshell.iconPath(DesktopEntries.heuristicLookup(busiest.iconName(row.program))?.icon ?? busiest.iconName(row.program), true)
                : ""
            IconImage {
                id: rowIcon
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 20
                visible: row.program !== null && !row.asking && row.iconSource !== "" && status === Image.Ready
                source: row.iconSource
            }
            GlassIcon {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                size: 18
                visible: row.program !== null && !row.asking && (row.iconSource === "" || rowIcon.status !== Image.Ready)
                name: row.program && row.program.name === "niri" ? "view_carousel" : "apps"
                color: Glass.inkSoft
            }
            Slot {
                anchors {
                    left: parent.left
                    leftMargin: row.asking ? 12 : 38
                    right: parent.right
                    rightMargin: row.asking ? 124 : 112
                    verticalCenter: parent.verticalCenter
                }
                text: row.program === null ? "" : (row.asking
                    ? Glass.t("Close " + row.label + "? Unsaved work may be lost", "Đóng " + row.label + "? Có thể mất việc chưa lưu") : row.label)
                strong: true
            }
            Slot {
                visible: !row.asking
                anchors { right: parent.right; rightMargin: 46; verticalCenter: parent.verticalCenter }
                widest: "99,9 GB"
                text: !row.program ? "" : (busiest.sortBy === "mem" ? row.memShown.value + " " + row.memShown.unit : row.program.percent + "%")
                align: Text.AlignRight
                ink: busiest.sortBy === "cpu" && row.program && row.program.percent >= 50 ? Glass.warnInk : Glass.ink
            }
            HeadButton {
                visible: row.asking
                anchors { right: parent.right; rightMargin: 46 }
                width: 64
                name: Glass.t("Close it", "Đóng")
                lit: true
                onTapped: { busiest.close(row.program); root.asked = "" }
                GlassText { anchors.centerIn: parent; text: Glass.t("Close", "Đóng"); strong: true }
            }
            HeadButton {
                id: closeBtn
                visible: row.can
                anchors { right: parent.right; rightMargin: 6 }
                width: 32
                name: row.asking ? Glass.t("Keep it", "Để yên") : Glass.t("Close " + row.label, "Đóng " + row.label)
                onTapped: { root.asked = row.asking ? "" : row.program.name; forget.restart() }
                GlassIcon { anchors.centerIn: parent; name: row.asking ? "undo" : "close"; color: closeBtn.hovered && !row.asking ? Glass.warnInk : Glass.ink }
            }
        }
    }
}
