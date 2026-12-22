import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.mizu.phone

// ColorOS 17 scrolling detail page frame: vertical stack of SectionCards with
// optional compact jump pills when there are multiple cards, thin scrollbar,
// and clean edge fades. Preserves `cards`, `scrollToTop`, `scrollToItem`,
// `scrollToCardTitle`, `tileWidth`, `halfWidth`, `fullWidth` for SettingsFace.
Item {
    id: page

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property var host: null
    default property alias content: column.data
    property alias overlay: overlayHost.data

    readonly property real cardWidth: Math.max(200, width - 20)
    readonly property real tileWidth: Math.floor((cardWidth - 36 - 24) / 3)
    readonly property real halfWidth: Math.floor((cardWidth - 36 - 12) / 2)
    readonly property real fullWidth: cardWidth - 36
    readonly property color fadeColor: host && host.backdropColor !== undefined ? host.backdropColor : SettingsLook.canvas(dark)

    function scrollToTop() {
        scrollAnim.stop()
        pageWheel.cancel()
        page.pinned = -1
        flick.contentY = 0
    }

    readonly property Item cards: column

    function scrollToItem(it) {
        if (!it)
            return
        const max = Math.max(0, flick.contentHeight - flick.height)
        const to = Math.max(0, Math.min(max, column.y + it.mapToItem(column, 0, 0).y - 40))
        scrollAnim.stop()
        pageWheel.cancel()
        page.pinned = -1
        scrollAnim.from = flick.contentY
        scrollAnim.to = to
        scrollAnim.start()
    }

    function scrollToCardTitle(title) {
        const kids = column.children
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (c.isSectionCard === true && c.title === title) {
                scrollToItem(c)
                break
            }
        }
    }

    property var sections: []
    property string sectionSig: ""

    function refreshSections() {
        if (!page.visible)
            return
        const out = []
        const kids = column.children
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (c.isSectionCard === true && c.visible && c.height > 0 && c.title !== "")
                out.push({ title: String(c.title), y: Math.round(c.y), accent: String(c.accent) })
        }
        const sig = JSON.stringify(out)
        if (sig === page.sectionSig)
            return
        page.sectionSig = sig
        page.sections = out
    }

    onVisibleChanged: {
        if (visible)
            Qt.callLater(page.refreshSections)
    }

    readonly property bool showChips: sections.length > 1
    readonly property real topGap: showChips ? 48 : 4

    property int pinned: -1
    property real pinnedY: 0

    readonly property int activeIdx: {
        if (page.pinned >= 0 && page.pinned < sections.length)
            return page.pinned
        let a = 0
        const y = flick.contentY + 40
        for (let i = 0; i < sections.length; i++) {
            if (column.y + sections[i].y - 16 <= y)
                a = i
        }
        if (flick.contentHeight - flick.height > 1 && flick.contentY >= flick.contentHeight - flick.height - 2)
            a = Math.max(0, sections.length - 1)
        return a
    }

    function scrollToSection(i) {
        if (i < 0 || i >= sections.length)
            return
        const max = Math.max(0, flick.contentHeight - flick.height)
        const to = Math.max(0, Math.min(max, column.y + sections[i].y - 12))
        scrollAnim.stop()
        pageWheel.cancel()
        page.pinned = i
        page.pinnedY = to
        scrollAnim.from = flick.contentY
        scrollAnim.to = to
        scrollAnim.start()
    }

    onActiveIdxChanged: {
        const it = chipRep.itemAt(activeIdx)
        if (!it)
            return
        const w = chipStrip.width
        if (it.x < chipStrip.contentX + 4)
            chipStrip.contentX = Math.max(0, it.x - 4)
        else if (it.x + it.width > chipStrip.contentX + w - 4)
            chipStrip.contentX = Math.max(0, Math.min(chipStrip.contentWidth - w, it.x + it.width - w + 4))
    }

    Connections {
        target: column
        function onImplicitHeightChanged() { Qt.callLater(page.refreshSections) }
        function onChildrenChanged() { Qt.callLater(page.refreshSections) }
    }

    Component.onCompleted: Qt.callLater(page.refreshSections)

    NumberAnimation {
        id: scrollAnim
        target: flick
        property: "contentY"
        duration: 240
        easing.type: Easing.OutCubic
    }

    WheelScroll {
        id: pageWheel
        step: 220
        pixelFactor: 4.0
        scroller: flick
        smooth: true
        onGlidingChanged: if (gliding) scrollAnim.stop()
    }

    Flickable {
        id: flick
        y: page.topGap
        width: parent.width
        height: parent.height - page.topGap
        contentWidth: width
        contentHeight: column.y + column.implicitHeight + 36
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        onContentYChanged: {
            PanelActivity.touch()
            if (page.pinned >= 0 && !scrollAnim.running && Math.abs(flick.contentY - page.pinnedY) > 3)
                page.pinned = -1
        }
        onMovementStarted: scrollAnim.stop()

        Column {
            id: column
            x: 0
            y: 8
            width: page.cardWidth
            spacing: 22
        }
    }

    Item {
        id: overlayHost
        anchors.fill: parent
        z: 60
    }

    Flickable {
        id: chipStrip
        visible: page.showChips
        x: 0
        y: 2
        width: page.width - 16
        height: 36
        contentWidth: chipRow.width + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const d = mt.wheelPx(event, true)
                chipStrip.contentX = Math.max(0, Math.min(chipStrip.contentWidth - chipStrip.width, chipStrip.contentX - d))
            }
        }

        Row {
            id: chipRow
            spacing: 8

            Repeater {
                id: chipRep
                model: page.sections

                delegate: SettingChip {
                    id: chip
                    required property var modelData
                    required property int index
                    capH: 32
                    fontSize: 12
                    label: chip.modelData.title
                    selected: chip.index === page.activeIdx
                    onClicked: page.scrollToSection(chip.index)
                }
            }
        }
    }

    Rectangle {
        y: page.topGap
        width: parent.width - 12
        height: 16
        opacity: flick.contentY > 2 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        gradient: Gradient {
            GradientStop { position: 0.0; color: page.fadeColor }
            GradientStop { position: 1.0; color: Qt.rgba(page.fadeColor.r, page.fadeColor.g, page.fadeColor.b, 0) }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width - 12
        height: 22
        opacity: flick.contentY < flick.contentHeight - flick.height - 2 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(page.fadeColor.r, page.fadeColor.g, page.fadeColor.b, 0) }
            GradientStop { position: 1.0; color: page.fadeColor }
        }
    }

    Rectangle {
        readonly property real track: flick.height - 16
        visible: flick.visibleArea.heightRatio < 1
        x: page.width - 8
        y: flick.y + 8 + flick.visibleArea.yPosition * track
        width: 4
        height: Math.max(28, flick.visibleArea.heightRatio * track)
        radius: 2
        color: SettingsLook.inkFaint(page.dark)
        antialiasing: true
    }
}
