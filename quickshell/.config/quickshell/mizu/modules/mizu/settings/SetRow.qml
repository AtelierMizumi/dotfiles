import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// One row of Catalog.js.
Item {
    id: root
    required property var row
    required property var links               // SettingsLinks.qml
    required property var phone
    property bool lit: false                 // found by a search

    readonly property var link: row.l ? links.table[row.l] : null
    readonly property var value: link ? (link.get ? link.get() : null) : (row.k ? SettingsService.get(row.k) : null)
    readonly property string title: Glass.t(row.t[0], row.t[1])
    readonly property string detail: link && link.detail ? link.detail() : (row.d ? Glass.t(row.d[0], row.d[1]) : "")
    readonly property var options: link && link.options ? link.options() : (row.o ?? []).map(o => ({ id: o[0], label: Glass.t(o[1], o[2]) }))
    function put(v) { root.link ? root.link.set(v) : SettingsService.set(root.row.k, v) }

    visible: !(link && link.hidden && link.hidden())
    height: visible ? body.height : 0

    Rectangle {
        anchors { fill: parent; margins: 2 }
        radius: Glass.radiusRow
        color: Glass.fillHover
        opacity: root.lit ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
    }
    Loader {
        id: body
        width: root.width
        sourceComponent: root.row.kind === "block" ? null : ({ switch: switchRow, choice: choiceRow, range: rangeRow, text: textRow, action: actionRow })[root.row.kind]
        // Named here: Quickshell only knows the files that something imports.
        Component.onCompleted: if (root.row.kind === "block") sourceComponent = ({ BlockPanels: panels, BlockBrightness: brightness, BlockScreens: screens, BlockWallpapers: wallpapers, BlockPalette: palette, BlockWidgets: widgets, BlockMotion: motion, BlockModels: models, BlockAbout: about, BlockTiles: tiles })[root.row.name]
    }
    Component { id: panels; BlockPanels { phone: root.phone; panels: root.row.panels } }
    Component { id: brightness; BlockBrightness { } }
    Component { id: screens; BlockScreens { } }
    Component { id: wallpapers; BlockWallpapers { } }
    Component { id: palette; BlockPalette { } }
    Component { id: widgets; BlockWidgets { set: root.row.set } }
    Component { id: motion; BlockMotion { } }
    Component { id: models; BlockModels { } }
    Component { id: about; BlockAbout { } }
    Component { id: tiles; BlockTiles { } }

    // The icon and the words at the left of a row that has a control of its own.
    component Words: Item {
        height: 60
        GlassIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: root.row.icon; size: 22 }
        Column {
            anchors { left: parent.left; leftMargin: 48; right: parent.right; verticalCenter: parent.verticalCenter }
            GlassText { width: parent.width; text: root.title; strong: true }
            GlassText { visible: text !== ""; width: parent.width; text: root.detail; size: Glass.textSmall; soft: true }
        }
    }

    Component {
        id: switchRow
        GlassRow { implicitHeight: 60; kind: "switch"; icon: root.row.icon; title: root.title; detail: root.detail; on: root.value === true; onTapped: root.put(!on) }
    }
    Component {
        id: actionRow
        GlassRow {
            id: action
            property bool asked: false
            implicitHeight: 60
            kind: "action"
            icon: root.row.icon
            danger: root.row.danger === true || asked
            title: asked ? Glass.t("Press again: ", "Bấm lần nữa: ") + root.title : root.title
            detail: root.detail
            onTapped: {
                if (root.row.confirm && !asked) {
                    asked = true
                    forget.restart()
                    return
                }
                asked = false
                root.link.run()
            }
            Timer { id: forget; interval: 3000; onTriggered: action.asked = false }
        }
    }
    Component {
        id: choiceRow
        Item {
            implicitHeight: root.row.wide ? 60 + pills.height + 12 : 60
            Words { width: root.row.wide ? parent.width - 16 : parent.width - pills.width - 32 }
            SetOptions {
                id: pills
                wraps: root.row.wide === true
                x: wraps ? 48 : parent.width - width - 13
                y: wraps ? 58 : 9
                width: wraps ? parent.width - 64 : implicitWidth
                options: root.options
                current: String(root.value ?? "")
                onPicked: id => root.put(id)
            }
        }
    }
    Component {
        id: rangeRow
        Item {
            id: range
            implicitHeight: 66
            readonly property real low: root.row.r[0]
            readonly property real high: root.row.r[1]
            readonly property real step: root.row.r[2]
            readonly property real at: Number(root.value)
            readonly property bool changed: root.link ? (root.link.changed?.() ?? false) : SettingsService.isModified(root.row.k)
            function snap(v) { return Number(Math.max(low, Math.min(high, low + Math.round((v - low) / step) * step)).toFixed(2)) }
            function say(v) { return v === 0 && root.row.zero ? Glass.t(root.row.zero[0], root.row.zero[1]) : v + Glass.t(root.row.r[3], root.row.r[4] ?? root.row.r[3]) }
            Words { height: 66; width: parent.width - 390 }
            OneKey {
                anchors { right: slider.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                visible: range.changed
                bare: true
                width: 38; height: 38
                icon: "undo"
                name: Glass.t("Back to the default", "Về mặc định")
                onTapped: root.link ? root.link.reset() : SettingsService.resetKey(root.row.k)
            }
            GlassSlider {
                id: slider
                anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
                width: 300
                implicitHeight: 42
                value: 100 * (range.at - range.low) / (range.high - range.low)
                caption: range.say(range.at)
                onMoved: percent => {
                    let v = range.snap(range.low + percent * (range.high - range.low) / 100)
                    // An arrow key smaller than a step still moves by one. (The wheel scrolls the page.)
                    if (!dragging && v === range.snap(range.at) && Math.abs(percent - value) > 0.01)
                        v = range.snap(range.at + (percent > value ? range.step : -range.step))
                    if (v !== range.at)
                        root.put(v)
                }
            }
        }
    }
    Component {
        id: textRow
        Item {
            implicitHeight: 60
            Words { width: parent.width - 420 }
            GlassField {
                id: field
                anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
                width: 380
                placeholder: root.row.hint ? Glass.t(root.row.hint[0], root.row.hint[1]) : ""
                readonly property string kept: String(root.value ?? "")
                onKeptChanged: if (!input.activeFocus) text = kept
                Component.onCompleted: text = kept
                function done() { if (text !== kept) root.put(text) }
                onAccepted: done()
                onCancelled: { text = kept; input.focus = false }
                input.onActiveFocusChanged: if (!input.activeFocus) done()
            }
        }
    }
}
