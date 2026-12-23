import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.bar.glass
import "../../bar/CalendarMath.js" as C
import "../../../common/functions/EventMath.js" as E
import "EventWords.js" as W

// A month of six weeks, always. Under it, when the card is large: what is coming, or the chosen day's entries, and the
// form to add or change one in the same place.
Item {
    id: root
    clip: true
    required property date today
    property bool small: true
    readonly property bool vi: SettingsService.get("system.language") !== "en"
    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7

    property int shift: 0
    property string chosen: ""                                  // a day's key; "": what is coming
    property int turning: 0                                      // which way the month is being turned
    readonly property var view: C.monthStart(root.today, root.shift)
    readonly property var cells: C.monthGrid(root.view, root.today, root.firstDay)
    readonly property string todayKey: E.keyOf(root.today)
    readonly property var byDay: CalendarCardService.byDay
    readonly property var entries: root.chosen !== "" ? (root.byDay[root.chosen] ?? []) : E.upcoming(CalendarCardService.events, root.today, 80)
    // Dynamic height capped at 4 visible rows so long lists scroll instead of overflowing the screen.
    readonly property int visibleRows: Math.min(4, Math.max(1, root.entries.length))
    readonly property int listHeight: root.visibleRows * 56
    readonly property int belowHeight: 40 + root.listHeight + 16

    function turn(by) {
        root.shift += by
        slide.from = by > 0 ? 24 : -24
        if (!Glass.reduced) slide.restart()
    }
    function goToday() { if (root.shift !== 0) root.turn(-root.shift); root.chosen = "" }
    function pick(cell) {
        root.chosen = root.chosen === cell.key && !form.shown ? "" : cell.key
        if (!cell.inMonth)
            root.turn(C.shiftFor(root.today, cell.y, cell.m) - root.shift)
    }

    // ===== month =====
    GlassText { x: 24; y: 17; text: W.month(root.view, root.vi); size: Glass.textTitle; strong: true }
    Row {
        anchors { right: parent.right; rightMargin: 16 }
        y: 14
        HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: Glass.t("This month", "Tháng này"); visible: root.shift !== 0; onTapped: root.goToday(); GlassIcon { anchors.centerIn: parent; name: "today" } }
        HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: Glass.t("Previous month", "Tháng trước"); onTapped: root.turn(-1); GlassIcon { anchors.centerIn: parent; name: "chevron_left" } }
        HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: Glass.t("Next month", "Tháng sau"); onTapped: root.turn(1); GlassIcon { anchors.centerIn: parent; name: "chevron_right" } }
        HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: root.small ? Glass.t("Show the entries", "Hiện các mục") : Glass.t("Only the month", "Chỉ hiện tháng"); onTapped: { form.close(); CalendarCardService.toggleSize() }
            GlassIcon { anchors.centerIn: parent; name: root.small ? "unfold_more" : "unfold_less" } }
    }
    readonly property real cell: (width - 32) / 7
    Repeater {
        model: 7
        GlassText {
            required property int index
            readonly property int day: (root.firstDay + index) % 7
            x: 16 + index * root.cell; y: 56; width: root.cell
            horizontalAlignment: Text.AlignHCenter
            text: (root.vi ? ["CN", "T2", "T3", "T4", "T5", "T6", "T7"] : C.DAY_NAMES)[day]
            size: Glass.textSmall; soft: true
        }
    }
    Item {
        id: grid
        x: 16; y: 80
        width: parent.width - 32; height: 6 * 37
        NumberAnimation { id: slide; target: sheet; property: "x"; to: 0; duration: Glass.closeMs; easing.type: Easing.OutCubic }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: wheel => root.turn(wheel.angleDelta.y > 0 ? -1 : 1) }
        Item {
            id: sheet
            width: parent.width; height: parent.height
            Repeater {
                model: 42
                Item {
                    id: day
                    required property int index
                    readonly property var it: root.cells[index]
                    readonly property bool now: it.key === root.todayKey
                    readonly property var list: root.byDay[it.key] ?? []
                    x: (index % 7) * root.cell; y: Math.floor(index / 7) * 37
                    width: root.cell; height: 37
                    HoverHandler { id: dayHover }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 34; height: 34; radius: 17
                        color: day.now ? Glass.active : (root.chosen === day.it.key ? Glass.fillHover : (dayHover.hovered ? Glass.fill : "transparent"))
                        Behavior on color { ColorAnimation { duration: Glass.pressMs } }
                    }
                    GlassText {
                        anchors.centerIn: parent
                        text: day.it.d
                        digits: true
                        strong: day.now
                        color: day.now ? Glass.blue : Glass.ink
                        opacity: day.it.inMonth || day.now ? 1 : 0.66
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 29; spacing: 2
                        Repeater {
                            model: Math.min(3, day.list.length)
                            Rectangle { required property int index; width: 4; height: 4; radius: 2; color: day.now ? Glass.blue : Glass.marks[day.list[index].color] }
                        }
                    }
                    FocusMark { anchors.fill: undefined; anchors.centerIn: parent; width: 36; height: 36; shown: dayPress.activeFocus; radius: 18 }
                    PressArea {
                        id: dayPress
                        anchors.fill: parent
                        holds: false
                        activeFocusOnTab: false
                        cursorShape: Qt.PointingHandCursor
                        onTapped: root.pick(day.it)
                        Accessible.role: Accessible.Button
                        Accessible.name: day.it.d + " " + W.month(root.view, root.vi) + (day.list.length > 0 ? Glass.t(", entries: ", ", số mục: ") + day.list.length : "")
                    }
                }
            }
        }
    }

    // ===== entries =====
    Item {
        id: below
        y: 316
        width: parent.width; height: root.belowHeight
        visible: opacity > 0
        opacity: root.small ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }

        Item {
            anchors.fill: parent
            visible: opacity > 0
            opacity: form.shown ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
            GlassText {
                x: 24; y: 6
                strong: true
                text: root.chosen === "" ? Glass.t("Coming up", "Sắp tới") : (root.chosen === root.todayKey ? Glass.t("Today", "Hôm nay") : W.when({ kind: "event" }, E.diffTo(root.today, root.chosen), root.vi))
            }
            HeadButton {
                anchors { right: parent.right; rightMargin: 16; verticalCenter: undefined }
                y: 0; width: 32; height: 32
                name: Glass.t("Sync Google Calendar", "Đồng bộ Google Calendar")
                enabled: !CalendarCardService.syncing
                onTapped: CalendarCardService.syncGcal()
                GlassIcon { anchors.centerIn: parent; name: "sync"; size: 20 }
            }
            GlassText {
                x: 24; y: 40; width: parent.width - 48; height: 56
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                visible: root.entries.length === 0
                soft: true
                text: CalendarCardService.syncing ? Glass.t("Syncing...", "Đang đồng bộ...") : (root.chosen === "" ? Glass.t("Nothing planned", "Chưa có gì sắp tới") : Glass.t("Nothing on this day", "Ngày này trống"))
            }
            ListView {
                id: list
                x: 12; y: 40
                width: parent.width - 24; height: root.listHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                model: root.entries
                delegate: Item {
                    id: row
                    required property var modelData
                    readonly property int diff: E.diffTo(root.today, modelData.date)
                    readonly property string state_: E.dueState(modelData, diff)
                    width: list.width; height: 56
                    Rectangle { anchors { fill: parent; topMargin: 2; bottomMargin: 2 } radius: Glass.radiusRow; color: point.hovered ? Glass.fill : "transparent" }
                    HoverHandler { id: point }
                    // Read-only Google Calendar entries: no local edit form.
                    // A deadline has a box to tick, an event its colour.
                    Rectangle {
                        readonly property bool deadline: row.modelData.kind === "deadline"
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: deadline ? 24 : 10; height: width; radius: width / 2
                        color: deadline ? (row.modelData.done ? Glass.active : Glass.fillHover) : Glass.marks[row.modelData.color]
                        GlassIcon { anchors.centerIn: parent; visible: parent.deadline && row.modelData.done; name: "check"; size: 20; color: Glass.blue }
                        PressArea {
                            anchors { fill: parent; margins: -8 }
                            enabled: parent.deadline
                            holds: false
                            cursorShape: Qt.PointingHandCursor
                            onTapped: CalendarCardService.setDone(row.modelData.id, !row.modelData.done)
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: row.modelData.title
                            Accessible.checked: row.modelData.done
                        }
                    }
                    Column {
                        x: 48; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 48 - 52
                        GlassText { width: parent.width; text: row.modelData.title; strong: true; opacity: row.modelData.done ? 0.6 : 1 }
                        GlassText {
                            width: parent.width
                            size: Glass.textSmall
                            color: row.state_ === "overdue" || row.state_ === "today" ? Glass.warnInk : Glass.inkSoft
                            text: [W.when(row.modelData, row.diff, row_vi), row.modelData.time, row.modelData.note].filter(t => t !== "").join(", ")
                            readonly property bool row_vi: root.vi
                        }
                    }
                    HeadButton {
                        anchors { right: parent.right; rightMargin: 10 }
                        width: 32; height: 32
                        visible: false
                        opacity: point.hovered || activeFocus ? 1 : 0
                        name: Glass.t("Delete ", "Xoá ") + row.modelData.title
                        onTapped: CalendarCardService.remove(row.modelData.id)
                        GlassIcon { anchors.centerIn: parent; name: "delete" }
                    }
                }
                WheelScroll { scroller: list }
            }
        }

        Item {
            id: form
            property bool shown: false
            property string editing: ""
            property string kind: "event"
            property int ink: 0
            readonly property var hour: E.normalizeTime(time.text)
            readonly property bool usable: title.text.trim() !== "" && hour !== null
            function begin(entry) {
                editing = entry ? entry.id : ""
                kind = entry ? entry.kind : "event"
                ink = entry ? entry.color : CalendarCardService.count % 5
                title.text = entry ? entry.title : ""
                note.text = entry ? entry.note : ""
                time.text = entry ? entry.time : ""
                root.chosen = entry ? entry.date : (root.chosen || root.todayKey)
                shown = true
                title.input.forceActiveFocus()
            }
            function close() { shown = false }
            function save() {
                if (!usable) return
                const it = { title: title.text, date: root.chosen, time: hour, note: note.text, color: ink, kind: kind }
                if (editing === "" ? CalendarCardService.add(it) !== "" : CalendarCardService.update(editing, it))
                    close()
            }
            x: 20; y: 4
            width: parent.width - 40; height: 226
            visible: opacity > 0
            enabled: shown
            opacity: shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }

            GlassField { id: title; width: parent.width; placeholder: Glass.t("What is it?", "Việc gì?"); onAccepted: form.save(); onCancelled: form.close() }
            GlassField { id: time; y: 50; width: 112; wrong: form.hour === null; placeholder: Glass.t("Time", "Giờ"); onAccepted: form.save(); onCancelled: form.close() }
            GlassField { id: note; x: 120; y: 50; width: parent.width - 120; placeholder: Glass.t("Note", "Ghi chú"); onAccepted: form.save(); onCancelled: form.close() }
            // A deadline can be late and can be ticked off; an event cannot.
            GlassRow { y: 100; x: -4; width: parent.width + 8; kind: "switch"; on: form.kind === "deadline"; title: Glass.t("It has to be done by then", "Phải xong trước lúc đó"); onTapped: form.kind = on ? "event" : "deadline" }
            Row {
                y: 168; spacing: 4
                Repeater {
                    model: 5
                    Item {
                        required property int index
                        width: 28; height: 36
                        Rectangle { anchors.centerIn: parent; width: form.ink === parent.index ? 22 : 14; height: width; radius: width / 2; color: Glass.marks[parent.index] }
                        PressArea { anchors.fill: parent; holds: false; cursorShape: Qt.PointingHandCursor; onTapped: form.ink = parent.index; Accessible.role: Accessible.RadioButton; Accessible.name: Glass.t("Colour ", "Màu ") + (parent.index + 1) }
                    }
                }
            }
            HeadButton { x: parent.width - 176; y: 168; width: 80; height: 36; anchors.verticalCenter: undefined; name: Glass.t("Cancel", "Huỷ"); onTapped: form.close(); GlassText { anchors.centerIn: parent; text: Glass.t("Cancel", "Huỷ") } }
            Rectangle {
                x: parent.width - 88; y: 168; width: 88; height: 36; radius: 18
                color: Glass.active
                opacity: form.usable ? 1 : 0.4
                GlassText { anchors.centerIn: parent; text: Glass.t("Save", "Lưu"); strong: true; color: Glass.activeInk }
                FocusMark { shown: savePress.activeFocus; radius: 20 }
                PressArea { id: savePress; anchors.fill: parent; holds: false; enabled: form.usable; cursorShape: Qt.PointingHandCursor; onTapped: form.save(); Accessible.role: Accessible.Button; Accessible.name: Glass.t("Save", "Lưu") }
            }
        }
    }
}
