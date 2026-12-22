import QtQuick
import "NotificationGrouping.js" as NG
import qs.modules.common.widgets
import qs.modules.mizu.phone

// Notifications card, grouped ListModel diffing, expand/collapse, clear-all animation,
// edit-mode add tray, and the overlapping "Notifications" / "Clear all" / "Add buttons" tag.
Item {
    id: root

    required property var mt
    required property bool faceVisible
    required property int tileColumns
    required property var unplacedTiles
    required property bool canAdd
    required property var togglesRef

    property bool wallOn: false
    property real cardAlpha: 0.78
    property real tileExtra: 0
    property real brightnessExtra: 0
    property bool editing: false
    property var notifications: []
    property real visibleBottomLeft: 1214
    property real visibleBottomRight: 1214
    property real visibleExtra: 0
    property real listBottomPad: 40

    signal notificationDismissed(var key)
    signal notificationActivated(var key)
    signal notificationsDismissed(var keys)
    signal notificationsCleared()
    signal panelCloseRequested()
    signal tileColumnsRequested(int columns)
    signal tileAddRequested(string id)

    x: 0
    y: 0
    width: 654
    height: 1214

    // "now" for the times on the cards; refreshed while the panel shows.
    property double nowMs: Date.now()

    Timer {
        interval: 20000
        repeat: true
        running: root.faceVisible
        onTriggered: root.nowMs = Date.now()
    }

    onFaceVisibleChanged: {
        if (faceVisible)
            nowMs = Date.now()
    }

    ListModel {
        id: listModel
    }

    // Which groups are opened (gid -> true). Kept here, not in the list's
    // delegates, so a group stays open while notifications come and go.
    property var expandedGroups: ({})

    function toggleGroup(gid) {
        const m = Object.assign({}, expandedGroups)
        if (m[gid])
            delete m[gid]
        else
            m[gid] = true
        expandedGroups = m
    }

    function groupItems(gid) {
        return NG.groupItems(notifications, gid)
    }

    function groupKeys(gid) {
        return NG.groupKeys(notifications, gid)
    }

    // Bring listModel in line with the groups of `notifications` (newest
    // first) by the smallest set of removes, moves and inserts.
    function syncNotifications() {
        const incoming = NG.groupsOf(notifications)
        const want = Object.create(null)
        for (let i = 0; i < incoming.length; i++)
            want[incoming[i].gid] = incoming[i].count

        const pruned = NG.pruneExpandedGroups(expandedGroups, want)
        if (pruned.changed)
            expandedGroups = pruned.next

        // Dismissed ones go.
        for (let i = listModel.count - 1; i >= 0; i--) {
            if (!(listModel.get(i).gid in want))
                listModel.remove(i)
        }

        // Then walk down the new order, fixing each row.
        for (let i = 0; i < incoming.length; i++) {
            const g = incoming[i]
            const n = g.n
            if (i < listModel.count && listModel.get(i).gid === g.gid) {
                const row = listModel.get(i)
                if (row.key !== n.key || row.app !== n.app || row.title !== n.title || row.body !== n.body
                        || row.urgency !== g.urgency || row.time !== n.time
                        || row.icon !== n.icon || row.groupCount !== g.count)
                    listModel.set(i, NG.cardData(g))
                continue
            }
            let found = -1
            for (let j = i + 1; j < listModel.count; j++) {
                if (listModel.get(j).gid === g.gid) {
                    found = j
                    break
                }
            }
            if (found >= 0) {
                listModel.move(found, i, 1)
                listModel.set(i, NG.cardData(g))
            } else {
                listModel.insert(i, NG.cardData(g))
            }
        }
    }

    onNotificationsChanged: syncNotifications()
    Component.onCompleted: syncNotifications()

    function ago(ms) {
        return NG.ago(nowMs, ms)
    }

    // Shadow under the notifications card
    Rectangle {
        x: 40 + (root.mt.quickFlat ? 0 : 5)
        y: 655 + 4 + root.tileExtra + root.brightnessExtra
        width: 575
        height: 515 - root.tileExtra - root.brightnessExtra
        radius: 41
        color: root.mt.pLineShadow
        antialiasing: true
        visible: !root.wallOn
    }

    Rectangle {
        id: notificationsCard
        x: 40
        y: 655 + root.tileExtra + root.brightnessExtra
        width: 575
        height: 515 - root.tileExtra - root.brightnessExtra
        radius: 41
        color: root.wallOn ? Qt.alpha(root.mt.pSurface, root.cardAlpha) : root.mt.pSurface
        border.width: 3
        border.color: root.mt.pLine
        clip: true
        antialiasing: true

        readonly property bool empty: root.notifications.length === 0
        property bool clearing: false

        signal clearAllTriggered()

        Timer {
            id: clearAllTimer
            interval: 5 * 35 + 140 + 20
            onTriggered: {
                root.notificationsCleared()
                notificationsCard.clearing = false
                root.panelCloseRequested()
            }
        }

        Column {
            id: emptyNote

            readonly property bool shown: notificationsCard.empty && !notificationsCard.clearing
            readonly property var lines: [
                "Nothing here. Suspiciously quiet.",
                "All caught up. Go touch some grass.",
                "No notifications. Even the group chat is asleep.",
                "Inbox zero. The phone is proud of you.",
                "Nothing new. Miku says hi anyway.",
                "Silence. Enjoy it while it lasts."
            ]
            property string line: lines[0]

            function pick() {
                let next = emptyNote.line
                while (emptyNote.lines.length > 1 && next === emptyNote.line)
                    next = emptyNote.lines[Math.floor(Math.random() * emptyNote.lines.length)]
                emptyNote.line = next
            }

            onShownChanged: if (shown) pick()
            Component.onCompleted: pick()

            x: (notificationsCard.width - width) / 2
            y: list.y + Math.max(10, (Math.min(list.height, 200) - height) / 2)
            width: 460
            spacing: 6
            opacity: emptyNote.shown ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 220 }
            }

            MaterialIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "bedtime"
                size: 26
                color: root.mt.pInkSub
                opacity: 0.8
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: emptyNote.line
                color: root.mt.pInkSub
                font.family: root.mt.fontFamily
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
        }

        WheelScroll { scroller: list }
        ListView {
            id: list
            x: 27
            y: 28
            width: 526
            height: Math.max(95.06, Math.min(notificationsCard.height - 28 - 3,
                                             root.visibleBottomLeft + root.visibleExtra
                                             - (notificationsCard.y + list.y)))
            bottomMargin: root.visibleExtra + Math.max(0, root.visibleBottomLeft - root.visibleBottomRight) + root.listBottomPad
            clip: true
            spacing: 7
            boundsBehavior: Flickable.StopAtBounds
            model: listModel
            onContentYChanged: PanelActivity.touch()

            add: Transition {
                NumberAnimation {
                    property: "opacity"; from: 0; to: 1; duration: 200
                }
            }

            remove: Transition {
                NumberAnimation {
                    property: "opacity"; to: 0; duration: 140
                }
            }

            displaced: Transition {
                NumberAnimation {
                    properties: "y"; duration: 240; easing.type: Easing.OutCubic
                }
            }

            footer: Item {
                width: 526
                height: 6
            }

            delegate: Item {
                id: row

                required property int index
                required property string gid
                required property var key
                required property string app
                required property string title
                required property string body
                required property double time
                required property int urgency
                required property string icon
                required property int groupCount

                readonly property bool group: groupCount > 1
                readonly property bool open: group && root.expandedGroups[gid] === true
                readonly property real headerH: 95.06

                width: 526
                height: headerH + (open ? 7 + childCol.implicitHeight : (group ? 8 : 0))
                clip: true
                Behavior on height {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                readonly property color peekTone: Qt.darker(root.mt.pSurfaceHover, 1.12)
                property real peekShow: row.open ? 0 : 1
                Behavior on peekShow { NumberAnimation { duration: 150 } }

                Rectangle {
                    visible: row.group
                    opacity: row.peekShow * head.slideOpacity
                    x: 9 + head.slideX
                    y: row.headerH - 30
                    width: 508
                    height: 35
                    radius: 16.5
                    color: row.peekTone
                    antialiasing: true
                }

                Rectangle {
                    visible: row.group
                    opacity: row.peekShow * head.slideOpacity
                    x: 18 + head.slideX
                    y: row.headerH - 30
                    width: 490
                    height: 38
                    radius: 16.5
                    color: Qt.darker(row.peekTone, 1.06)
                    antialiasing: true
                }

                NotificationCard {
                    id: head

                    key: row.key
                    app: row.app
                    title: row.open ? row.groupCount + " notifications" : row.title
                    body: row.open ? "Swipe to clear them all" : row.body
                    time: row.time
                    urgency: row.urgency
                    icon: row.icon
                    agoText: root.ago(row.time)
                    groupCount: row.groupCount
                    expanded: row.open
                    blocked: notificationsCard.clearing
                    clearIndex: row.index

                    onDismissed: {
                        if (row.group)
                            root.notificationsDismissed(root.groupKeys(row.gid))
                        else
                            root.notificationDismissed(row.key)
                    }
                    onToggled: root.toggleGroup(row.gid)
                    onActivated: root.notificationActivated(row.key)

                    Connections {
                        target: notificationsCard
                        function onClearAllTriggered() { head.clearOut() }
                    }
                }

                Column {
                    id: childCol
                    x: 14
                    y: row.headerH + 7
                    spacing: 7
                    opacity: row.open ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }

                    Repeater {
                        model: row.open ? root.groupItems(row.gid) : []

                        delegate: NotificationCard {
                            required property var modelData

                            key: modelData.key
                            app: modelData.app
                            title: modelData.title
                            body: modelData.body
                            time: modelData.time
                            urgency: modelData.urgency
                            icon: modelData.icon
                            agoText: root.ago(modelData.time)
                            cardWidth: 512
                            blocked: notificationsCard.clearing
                            onDismissed: root.notificationDismissed(modelData.key)
                            onActivated: root.notificationActivated(modelData.key)
                        }
                    }
                }
            }
        }

        // Scrollbar for the real list (only when there's more than fits)
        Rectangle {
            visible: !notificationsCard.empty && list.visibleArea.heightRatio < 1
            readonly property real track: list.height - root.visibleExtra - Math.max(0, root.visibleBottomLeft - root.visibleBottomRight)
            x: 563
            y: 28 + list.visibleArea.yPosition * track
            width: 6
            height: Math.max(30, list.visibleArea.heightRatio * track)
            radius: 3
            color: root.mt.pSurfaceRing
            antialiasing: true
        }
    }

    QuickPanelEditTray {
        mt: root.mt
        cardY: notificationsCard.y
        cardHeight: notificationsCard.height
        editing: root.editing
        tileColumns: root.tileColumns
        unplacedTiles: root.unplacedTiles
        canAdd: root.canAdd
        togglesRef: root.togglesRef
        visibleBottomLeft: root.visibleBottomLeft
        visibleBottomRight: root.visibleBottomRight
        visibleExtra: root.visibleExtra
        listBottomPad: root.listBottomPad
        onTileColumnsRequested: columns => root.tileColumnsRequested(columns)
        onTileAddRequested: id => root.tileAddRequested(id)
    }

    // The "Notifications" tag sitting on the card's top edge.
    Rectangle {
        id: tag

        x: 212
        y: 639 + root.tileExtra + root.brightnessExtra
        width: 229
        height: 31
        radius: 27
        color: tagArea.containsMouse && !notificationsCard.empty && !notificationsCard.clearing ? root.mt.accentMint : root.mt.pSurface
        border.width: 3
        border.color: root.mt.pLine
        antialiasing: true

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }

        Text {
            anchors.centerIn: parent
            text: root.editing ? "Add buttons"
                : (tagArea.containsMouse && !notificationsCard.empty && !notificationsCard.clearing ? "Clear all" : "Notifications")
            color: root.mt.pInk
            font.family: root.mt.fontFamily
            font.pixelSize: 20
            font.weight: Font.ExtraBold
            font.styleName: root.mt.fontStyleBold
        }

        MouseArea {
            id: tagArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.editing && !notificationsCard.empty && !notificationsCard.clearing
            cursorShape: notificationsCard.empty ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: {
                notificationsCard.clearing = true
                notificationsCard.clearAllTriggered()
                clearAllTimer.restart()
            }
        }
    }
}
