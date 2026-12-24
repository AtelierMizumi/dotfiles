import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.common.widgets
import "Catalog.js" as C

// Settings, on the phone held sideways: the pages at the left, the rows of one at the right. What is on them is Catalog.js.
FocusScope {
    id: root
    required property var phone
    property bool active: false
    property int at: 0
    property var hits: []
    property string litRow: ""
    readonly property bool searching: field.text.trim() !== ""
    readonly property var page: C.PAGES[root.at]

    SettingsLinks { id: links_; phone: root.phone }

    function goTo(id) {
        const i = C.at(id)
        if (i >= 0)
            root.open(i, "")
    }
    function open(i, row) {
        field.text = ""
        root.litRow = row
        if (i !== root.at) {
            root.at = i
            SettingsService.set("settings.page", C.PAGES[i].id)
        }
        view.contentY = 0
        if (row !== "") {
            reveal.restart()
            unlight.restart()
        }
    }
    function restore() { if (SettingsService.loaded) root.goTo(SettingsService.get("settings.page")) }
    Component.onCompleted: root.restore()
    Connections { target: SettingsService; function onLoadedChanged() { root.restore() } }
    onActiveChanged: if (!active) field.text = ""

    // Typing anywhere searches.
    Keys.onPressed: event => {
        if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            field.text += event.text
            field.input.forceActiveFocus()
            event.accepted = true
        }
    }

    readonly property int corner: 54             // of the display
    Rectangle { anchors.fill: parent; radius: root.corner; color: Qt.alpha(Glass.base, 0.86) }
    Rectangle { width: 398; height: parent.height; topLeftRadius: root.corner; bottomLeftRadius: root.corner; color: Glass.fill }

    // A click beside a control leaves the field it was in; it is not a click beside the phone.
    MouseArea { anchors.fill: parent; onPressed: root.forceActiveFocus() }

    // ===== the pages =====
    GlassField {
        id: field
        x: 86; y: 26
        width: 290; height: 46
        radius: 23
        placeholder: Glass.t("Search settings", "Tìm cài đặt")
        onTextChanged: root.hits = C.find(text)
        onCancelled: { text = ""; root.forceActiveFocus() }
        onAccepted: if (root.hits.length > 0) root.open(root.hits[0].page, root.hits[0].section + "." + root.hits[0].row)
    }
    Column {
        x: 86; y: 90
        width: 290
        Repeater {
            model: C.PAGES
            Item {
                id: tab
                required property var modelData
                required property int index
                width: 290
                height: 50 + (index > 0 && C.PAGES[index - 1].group !== modelData.group ? 14 : 0)
                GlassRow {
                    anchors.bottom: parent.bottom
                    width: 290; height: 50
                    kind: "action"
                    icon: tab.modelData.icon
                    title: Glass.t(tab.modelData.t[0], tab.modelData.t[1])
                    picked: tab.index === root.at && !root.searching
                    onTapped: root.open(tab.index, "")
                }
            }
        }
    }

    // ===== one page =====
    GlassText {
        id: heading
        x: view.x; y: 26
        height: 46
        verticalAlignment: Text.AlignVCenter
        text: root.searching ? Glass.t("Found", "Kết quả") : Glass.t(root.page.t[0], root.page.t[1])
        size: 30
        strong: true
    }
    Flickable {
        id: view
        readonly property int wide: root.page.wide && !root.searching ? 1100 : 920
        x: 398 + Math.round((root.width - 398 - wide) / 2)
        y: 90
        width: wide
        height: root.height - 90
        contentHeight: (root.searching ? found.height : sections.height) + 40
        clip: true
        interactive: contentHeight > height
        activeFocusOnTab: false

        Column {
            id: sections
            visible: !root.searching
            width: view.width
            spacing: 22
            Repeater {
                model: root.page.sections
                Column {
                    id: section
                    required property var modelData
                    required property int index
                    width: sections.width
                    GlassText { visible: section.modelData.t !== undefined; x: 13; height: 32; text: section.modelData.t ? Glass.t(section.modelData.t[0], section.modelData.t[1]) : ""; strong: true; soft: true }
                    Rectangle {
                        width: parent.width
                        height: rows.height + (bare ? 0 : 12)
                        readonly property bool bare: section.modelData.bare === true || root.page.wide === true
                        radius: 26
                        color: bare ? "transparent" : Glass.fill
                        Column {
                            id: rows
                            x: parent.bare ? 0 : 6; y: x
                            width: parent.width - 2 * x
                            Repeater {
                                model: section.modelData.rows
                                SetRow {
                                    required property var modelData
                                    required property int index
                                    readonly property string place: section.index + "." + index
                                    width: rows.width
                                    row: modelData
                                    links: links_
                                    phone: root.phone
                                    lit: root.litRow === place
                                    onLitChanged: if (lit) root.litItem = this
                                    Component.onCompleted: if (lit) root.litItem = this
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            id: found
            visible: root.searching
            width: view.width
            Repeater {
                model: root.searching ? root.hits.slice(0, 11) : []
                GlassRow {
                    required property var modelData
                    width: found.width
                    implicitHeight: 58
                    kind: "action"
                    icon: modelData.it.icon ?? C.PAGES[modelData.page].icon
                    title: Glass.t(modelData.it.t[0], modelData.it.t[1])
                    detail: Glass.t(modelData.where[0], modelData.where[1])
                    onTapped: root.open(modelData.page, modelData.section + "." + modelData.row)
                }
            }
            GlassText { visible: root.hits.length === 0; x: 13; y: 20; height: 60; verticalAlignment: Text.AlignVCenter; text: Glass.t("Nothing by that name", "Không có mục nào như vậy"); soft: true }
        }
    }
    WheelScroll { scroller: view; smooth: true }
    Rectangle {
        visible: view.interactive
        x: view.x + view.width + 14
        y: view.y + Math.round(view.visibleArea.yPosition * view.height)
        width: 4; radius: 2
        height: Math.round(view.visibleArea.heightRatio * view.height)
        color: Glass.track
    }

    // Bring the row that was searched for into view, and stop lighting it after a while.
    property var litItem: null
    Timer {
        id: reveal
        interval: 60
        onTriggered: {
            if (!root.litItem)
                return
            const y = root.litItem.mapToItem(view.contentItem, 0, 0).y
            view.contentY = Math.max(0, Math.min(y - view.height / 3, view.contentHeight - view.height))
        }
    }
    Timer { id: unlight; interval: 2200; onTriggered: { root.litRow = ""; root.litItem = null } }
}
