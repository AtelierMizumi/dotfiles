import QtQuick
import Quickshell
import "../../common/functions/Extras.js" as X
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.phone

// Clipboard history, made for the phone: one column. The list of what you
// copied scrolls on top (mouse wheel, Up / Down, or drag), and a sheet at the
// bottom shows the whole of whatever is picked -- read all of it, select part of
// it with the mouse, or copy the lot with the Copy key (or Enter). Images that
// were copied show as a picture. Typing after "clip " filters the list. Click
// an entry to pick it, double-click to copy it right away.
//
// Pure UI. `entries` is the (already filtered) list from ExtrasSource --
// [{ id, preview, image, line }], newest first -- and `fullText` /
// `fullImage` are the picked entry's contents, which ExtrasSource loads when
// this card reports a new pick (`highlighted`).
PhoneCard {
    id: root

    property var entries: []
    property bool available: true
    property string fullText: ""
    property string fullImage: ""
    // The whole entry is still being fetched / could not be fetched. Until it is
    // here the card does not show the short preview as if it were the text.
    property bool loading: false
    property bool failed: false
    // What the decoder said when it failed (its stderr), shown under the message.
    property string error: ""
    property string filter: ""

    property int current: 0
    readonly property var currentEntry: (current >= 0 && current < entries.length) ? entries[current] : null

    signal highlighted(var entry)
    signal copyRequested(var entry)
    signal deleteRequested(var entry)
    signal closeRequested()

    // The id of the picked entry, so a refresh that shifts every index
    // (a new copy lands on top) keeps the same entry picked.
    property string currentId: ""

    // The entry at index i, read straight from `entries`. The change handlers below
    // must use this and NOT `currentEntry`: inside onEntriesChanged / onCurrentChanged
    // that binding has not been re-evaluated yet, so it still holds the PREVIOUS
    // entry (or null). Using it made the sheet show the entry one step behind the
    // one that was highlighted, and left the newest entry blank.
    function entryAt(i) {
        return (i >= 0 && i < entries.length) ? entries[i] : null
    }

    onEntriesChanged: {
        let idx = -1
        if (currentId !== "") {
            for (let i = 0; i < entries.length; i++) {
                if (entries[i].id === currentId) {
                    idx = i
                    break
                }
            }
        }
        if (idx < 0)
            idx = 0
        if (idx !== current)
            current = idx            // onCurrentChanged reports the pick
        else
            highlighted(entryAt(current))
    }
    onCurrentChanged: {
        const e = entryAt(current)
        currentId = e ? e.id : ""
        list.positionViewAtIndex(Math.max(0, current), ListView.Contain)
        highlighted(e)
    }
    onFilterChanged: {
        currentId = ""
        current = 0
    }

    function nav(dx, dy) {
        if (entries.length === 0)
            return
        current = Math.max(0, Math.min(entries.length - 1, current + dy + dx))
    }

    function activate() {
        const e = entryAt(current)
        if (e)
            copyRequested(e)
    }

    readonly property color darkInk: Glass.activeInk

    // ===== the room =====
    readonly property real headH: 44
    readonly property real barH: 62
    readonly property real rowH: 58
    readonly property real rowGap: 8
    readonly property real listY: headH + 12
    // The sheet wants about two fifths of the page, never less than it needs. The
    // list then shows whole rows only (no row cut off at the bottom), and the sheet
    // takes the little that is left over.
    readonly property real sheetWant: Math.max(214, Math.min(340, Math.round(pageH * 0.42)))
    readonly property int listRows: Math.max(1, Math.floor((pageH - listY - 12 - sheetWant + rowGap) / (rowH + rowGap)))
    readonly property real listH: listRows * (rowH + rowGap) - rowGap
    readonly property real sheetH: pageH - listY - listH - 12

    // ===== head: what this is, and how many =====
    Item {
        id: head

        width: root.pageW
        height: root.headH

        GlassIcon {
            id: headIcon
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            name: "content_paste"
            size: 30
        }

        Text {
            anchors.left: headIcon.right
            anchors.leftMargin: 12
            anchors.right: countChip.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: root.filter === "" ? Glass.t("Clipboard", "Đã sao chép") : Glass.t("Matching “", "Khớp “") + X.oneLine(root.filter, 18) + "”"
            color: Glass.ink
            font.family: Glass.font
            font.pixelSize: 26
            font.weight: Font.DemiBold
        }

        PhonePlate {
            id: countChip

            visible: root.available
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(54, countText.implicitWidth + 36)
            height: 38
            radius: height / 2
            Text {
                id: countText
                anchors.centerIn: parent
                text: root.entries.length
                color: Glass.inkSoft
                font.family: Glass.font
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
        }
    }

    // ===== the list =====
    WheelScroll { scroller: list }
    ListView {
        id: list

        x: 0
        y: root.listY
        width: root.pageW
        height: root.listH
        clip: true
        spacing: root.rowGap
        boundsBehavior: Flickable.StopAtBounds
        model: root.entries
        currentIndex: root.current
        visible: root.entries.length > 0

        delegate: Item {
            id: row

            required property var modelData
            required property int index

            readonly property bool sel: index === root.current

            width: list.width
            height: root.rowH

            PhonePlate {
                anchors.fill: parent
                radius: height / 2
                fill: row.sel ? Glass.active : (rowArea.containsMouse ? Glass.fillHover : Glass.fill)

                Rectangle {
                    id: glyphDisc
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 18
                    color: row.sel ? Qt.alpha(Glass.blue, 0.14) : Glass.fillHover

                    GlassIcon {
                        anchors.centerIn: parent
                        name: row.modelData.image ? "image" : "notes"
                        size: 22
                        color: row.sel ? Glass.blue : Glass.inkSoft
                    }
                }

                Text {
                    anchors.left: glyphDisc.right
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: row.modelData.image ? X.imageLabel(row.modelData.preview) : X.oneLine(row.modelData.preview, 80)
                    color: row.sel ? root.darkInk : Glass.ink
                    font.family: Glass.font
                    font.pixelSize: 20
                    font.weight: row.sel ? Font.DemiBold : Font.Medium
                }
            }

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.current = row.index
                onDoubleClicked: root.copyRequested(row.modelData)
            }
        }
    }

    // a thin scroll cue for a long list, out in the phone's margin on the right
    Rectangle {
        visible: list.visible && list.contentHeight > list.height
        x: root.pageW + 11
        y: list.y + (list.height - height) * (list.contentY / Math.max(1, list.contentHeight - list.height))
        width: 6
        height: Math.max(30, list.height * list.height / Math.max(1, list.contentHeight))
        radius: 3
        color: Glass.track
    }

    // empty / unavailable
    Text {
        x: 20
        y: root.headH + 40
        width: root.pageW - 40
        height: list.height - 40
        visible: root.entries.length === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: Glass.inkSoft
        font.family: Glass.font
        font.pixelSize: 21
        font.weight: Font.Medium
        lineHeight: 1.25
        text: !root.available
            ? Glass.t("Clipboard history needs cliphist and wl-clipboard.", "Cần cài cliphist và wl-clipboard để có lịch sử sao chép.")
            : (root.filter !== "" ? Glass.t("Nothing in your history matches that.", "Không có mục nào khớp.") : Glass.t("Nothing copied yet.", "Chưa sao chép gì."))
    }

    // ===== the sheet: the whole of the picked entry =====
    PhonePlate {
        id: sheet

        y: root.pageH - root.sheetH
        width: root.pageW
        height: root.sheetH
        radius: 32

        // the text well
        Rectangle {
            id: well

            x: 14
            y: 14
            width: sheet.faceW - 28
            height: sheet.faceH - 28 - root.barH + 6
            radius: 20
            color: Glass.fillHover
            clip: true

            // text entry: everything, selectable
            WheelScroll { scroller: flick }
            Flickable {
                id: flick

                anchors.fill: parent
                anchors.margins: 14
                contentWidth: width
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: root.currentEntry !== null && !root.currentEntry.image
                flickableDirection: Flickable.VerticalFlick

                TextEdit {
                    id: body
                    width: flick.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    // the whole text; the short preview only when it could not be loaded
                    text: root.loading ? "" : (root.fullText !== "" || !root.failed ? root.fullText : (root.currentEntry ? root.currentEntry.preview : ""))
                    color: Glass.ink
                    selectionColor: Glass.blue
                    selectedTextColor: Glass.ink
                    font.family: "monospace"
                    font.pixelSize: 17
                    Keys.onEscapePressed: root.closeRequested()
                }
            }

            // image entry
            Image {
                id: pic
                anchors.fill: parent
                anchors.margins: 10
                visible: root.currentEntry !== null && root.currentEntry.image && !root.loading
                source: root.fullImage
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false // one-off preview of a temp file; don't keep decoded copies of every image browsed
                smooth: true
                // A copied screenshot can be 4K+ (30 MB+ decoded). The preview
                // is a small card, so decode it to at most this box.
                sourceSize: Qt.size(1400, 1400)
            }

            // the picture could not be read (a format Qt does not know)
            Text {
                anchors.fill: parent
                anchors.margins: 14
                visible: pic.visible && pic.status === Image.Error
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                color: Glass.inkSoft
                font.family: Glass.font
                font.pixelSize: 19
                font.weight: Font.Medium
                text: Glass.t("This picture’s format can’t be shown here. Copy still works.", "Không xem được định dạng ảnh này. Vẫn sao chép lại được.")
            }

            Text {
                anchors.centerIn: parent
                visible: root.currentEntry === null || root.loading || (root.failed && root.currentEntry.image && root.fullImage === "")
                width: parent.width - 28
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.currentEntry === null ? Glass.t("Pick something above", "Chọn một mục ở trên")
                    : (root.loading ? Glass.t("Loading…", "Đang tải…")
                        : Glass.t("Could not load this picture", "Không tải được ảnh này") + (root.error !== "" ? "\n" + X.oneLine(root.error, 120) : ""))
                color: Glass.inkSoft
                font.family: Glass.font
                font.pixelSize: 20
                font.weight: Font.Medium
            }

            // little scroll cue for long text
            Rectangle {
                visible: flick.visible && flick.contentHeight > flick.height
                x: parent.width - 11
                y: 14 + (flick.height - height) * (flick.contentY / Math.max(1, flick.contentHeight - flick.height))
                width: 6
                height: Math.max(24, flick.height * flick.height / Math.max(1, flick.contentHeight))
                radius: 3
                color: Glass.track
            }
        }

        // the keys under the well: what it is, delete, copy
        Item {
            x: 14
            y: well.y + well.height + 6
            width: sheet.faceW - 28
            height: root.barH - 14

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.right: delKey.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                color: Glass.inkSoft
                font.family: Glass.font
                font.pixelSize: 17
                font.weight: Font.Medium
                text: {
                    const e = root.currentEntry
                    if (!e)
                        return ""
                    if (e.image)
                        return X.imageLabel(e.preview)
                    if (root.loading)
                        return Glass.t("Loading…", "Đang tải…")
                    if (root.failed && root.fullText === "")
                        return Glass.t("Only the beginning could be loaded", "Chỉ tải được phần đầu")
                    const t = root.fullText
                    const lines = t.split("\n").length
                    return Glass.t(t.length + " characters, " + lines + (lines === 1 ? " line" : " lines"), t.length + " ký tự, " + lines + " dòng")
                }
            }

            PhoneKey {
                id: delKey
                anchors.right: copyKey.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                height: 50
                icon: "delete"
                name: Glass.t("Delete", "Xoá")
                iconSize: 26
                enabled: root.currentEntry !== null
                onClicked: root.deleteRequested(root.currentEntry)
            }

            PhoneKey {
                id: copyKey
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 150
                height: 50
                label: Glass.t("Copy", "Sao chép")
                fontSize: 22
                lit: true
                enabled: root.currentEntry !== null
                onClicked: root.activate()
            }
        }
    }
}
