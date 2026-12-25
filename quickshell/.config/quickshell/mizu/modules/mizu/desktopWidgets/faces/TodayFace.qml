import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.bar.glass
import "TodayRows.js" as R

// Small: the next three things, today's entry of the calendar first. Large: every task, to sort by its handle, delete and
// clear. Both keep their size whatever is in them.
Item {
    id: root
    clip: true
    required property date now
    property bool small: true
    readonly property bool vi: SettingsService.get("system.language") !== "en"
    readonly property var tasks: { TodoService.rev; return TodoService.tasks() }
    readonly property var wanted: R.rows(CalendarCardService.events, root.tasks, root.now, 3)
    readonly property var entry: R.next(CalendarCardService.events, root.now)
    readonly property int open: TodoService.total - TodoService.doneCount

    // ===== what the small card shows now =====
    // Rows wait while one is being edited, and for a moment after a tick, so that a slip can be taken back.
    property var shown: []
    property int editing: 0
    readonly property bool waits: root.editing > 0 || linger.running
    function follow() {
        if (root.waits || R.same(root.shown, root.wanted))
            return
        if (Glass.reduced || root.shown.length === 0 || !root.small)
            root.shown = root.wanted
        else if (!fade.running)
            fade.start()
    }
    onWantedChanged: root.follow()
    onWaitsChanged: root.follow()
    onSmallChanged: { linger.stop(); root.shown = root.wanted }
    Component.onCompleted: root.shown = root.wanted
    Timer { id: linger; interval: 1500 }
    SequentialAnimation {
        id: fade
        NumberAnimation { target: three; property: "opacity"; to: 0; duration: Glass.fadeMs / 2 }
        ScriptAction { script: root.shown = root.wanted }
        NumberAnimation { target: three; property: "opacity"; to: 1; duration: Glass.fadeMs / 2 }
        onFinished: root.follow()
    }
    function tick(row) {
        if (row.kind === "event") {
            CalendarCardService.setDone(row.id, true)
            return
        }
        linger.restart()
        TodoService.toggle(row.index)
    }

    // ===== the top line: the title, or the field for a new task in its place =====
    Item {
        width: parent.width; height: 56
        opacity: add.shown ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        GlassText { id: title; x: 24; y: 17; text: Glass.t("Today", "Hôm nay"); size: Glass.textTitle; strong: true }
        GlassText {
            anchors { left: title.right; leftMargin: 10; baseline: title.baseline }
            soft: true; digits: true
            text: TodoService.total === 0 ? "" : (root.open === 0 ? Glass.t("all done", "xong hết") : root.open + Glass.t(" to do", " việc"))
        }
        Row {
            anchors { right: parent.right; rightMargin: 16 }
            y: 14
            HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: Glass.t("Add a task", "Thêm việc"); onTapped: add.begin(); GlassIcon { anchors.centerIn: parent; name: "add"; size: 22 } }
            HeadButton { width: 32; height: 32; anchors.verticalCenter: undefined; name: root.small ? Glass.t("Show every task", "Hiện mọi việc") : Glass.t("Only what is next", "Chỉ hiện việc sắp tới"); onTapped: TodoService.toggleSize()
                GlassIcon { anchors.centerIn: parent; name: root.small ? "unfold_more" : "unfold_less" } }
        }
    }
    Item {
        id: add
        property bool shown: false
        function begin() { field.text = ""; shown = true; field.input.forceActiveFocus() }
        function close() { shown = false; field.input.focus = false }
        // The field stays for the next one; an empty one closes it.
        function save() { if (TodoService.add(field.text)) field.text = ""; else close() }
        x: 16; y: 10
        width: parent.width - 32; height: 42
        enabled: shown
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
        GlassField { id: field; width: parent.width - 40; placeholder: Glass.t("What has to be done?", "Cần làm gì?"); onAccepted: add.save(); onCancelled: add.close() }
        HeadButton { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 32; height: 32; name: Glass.t("Close", "Đóng"); onTapped: add.close(); GlassIcon { anchors.centerIn: parent; name: "close" } }
    }

    component Empty: GlassText {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        soft: true
        text: root.tasks.length > 0 ? Glass.t("Nothing left for today", "Hôm nay xong hết rồi") : Glass.t("Nothing yet. Press + to add a task.", "Hôm nay trống. Bấm + để thêm việc.")
    }

    // ===== small =====
    Item {
        id: three
        x: 12; y: 54
        width: parent.width - 24; height: 132
        visible: root.small
        Empty { anchors.fill: parent; visible: root.shown.length === 0 }
        Repeater {
            model: 3
            TaskRow {
                id: slot
                required property int index
                readonly property var it: root.shown[index] ?? { kind: "", title: "", time: "", index: -1, id: "", color: 0, tick: false }
                y: index * 44
                width: three.width
                visible: it.kind !== ""
                title: it.title; time: it.time
                ticks: it.tick; edits: it.kind === "task"
                mark: Glass.marks[it.color]
                done: it.kind === "task" && root.tasks[it.index]?.done === true
                onTicked: root.tick(it)
                onRenamed: text => TodoService.edit(it.index, text)
                onEditingChanged: root.editing += editing ? 1 : -1
            }
        }
    }

    // ===== large =====
    Item {
        visible: !root.small
        y: 54
        width: parent.width; height: root.height - y
        TaskRow {
            id: entryRow
            x: 12; width: parent.width - 24
            visible: root.entry !== null
            title: root.entry?.title ?? ""; time: root.entry?.time ?? ""
            ticks: root.entry?.kind === "deadline" && root.entry?.source !== "gcal"; edits: false
            mark: Glass.marks[root.entry?.color ?? 0]
            onTicked: CalendarCardService.setDone(root.entry.id, true)
        }
        Empty { x: 12; width: parent.width - 24; height: 88; y: list.y; visible: TodoService.total === 0 }
        ListView {
            id: list
            property int held: -1                      // the row being moved
            x: 12; y: entryRow.visible ? 44 : 0
            width: parent.width - 24; height: parent.height - 56 - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height && held < 0
            // Rows are kept: one that scrolled away would lose the pointer that moves it.
            cacheBuffer: 4000
            model: TodoService.items
            moveDisplaced: Transition { enabled: !Glass.reduced; NumberAnimation { property: "y"; duration: Glass.pressMs; easing.type: Easing.OutCubic } }
            delegate: TaskRow {
                id: row
                required property int index
                required property var model
                width: list.width
                title: model.title; done: model.done
                tools: 64
                opacity: list.held >= 0 && list.held !== index ? 0.6 : 1
                onTicked: TodoService.toggle(index)
                onRenamed: text => TodoService.edit(index, text)
                Row {
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    opacity: row.hovered || bin.activeFocus || list.held === row.index ? 1 : 0
                    HeadButton { id: bin; width: 32; height: 32; anchors.verticalCenter: undefined; name: Glass.t("Delete ", "Xoá ") + row.title; onTapped: TodoService.remove(row.index); GlassIcon { anchors.centerIn: parent; name: "delete" } }
                    Item {
                        width: 32; height: 32
                        GlassIcon { anchors.centerIn: parent; name: "drag_indicator" }
                        MouseArea {
                            id: handle
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            onPressed: list.held = row.index
                            onPositionChanged: mouse => {
                                const y = handle.mapToItem(list.contentItem, mouse.x, mouse.y).y
                                const to = Math.max(0, Math.min(list.count - 1, Math.floor(y / 44)))
                                if (TodoService.move(row.index, to)) {
                                    list.held = to
                                    list.positionViewAtIndex(to, ListView.Contain)
                                }
                            }
                            onReleased: drop()
                            onCanceled: drop()
                            function drop() { list.held = -1; TodoService.commitOrder() }
                            Accessible.role: Accessible.Grip
                            Accessible.name: Glass.t("Move ", "Dời ") + row.title
                        }
                    }
                }
            }
            WheelScroll { scroller: list }
        }
        HeadButton {
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: undefined; bottom: parent.bottom; bottomMargin: 14 }
            width: 220; height: 32
            enabled: TodoService.doneCount > 0
            opacity: enabled ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
            name: Glass.t("Clear what is done", "Xoá việc đã xong")
            onTapped: TodoService.clearDone()
            GlassText { anchors.centerIn: parent; digits: true; text: Glass.t("Clear what is done", "Xoá việc đã xong") + " (" + TodoService.doneCount + ")" }
        }
    }
}
