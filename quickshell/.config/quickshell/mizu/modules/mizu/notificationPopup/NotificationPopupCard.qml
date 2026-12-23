import QtQuick
import Quickshell.Widgets
import qs.modules.common.glass

// One Glass v3 notification card for NotificationPopup.qml.
// Pure UI: reports click (activated), middle-click (closed), right-click/swipe (dismissed), hover, and finished.
Item {
    id: card

    required property string key
    required property string app
    required property string title
    required property string body
    required property int urgency
    required property string icon
    required property bool leaving

    property real cardWidth: 420
    property real cardHeight: 104

    readonly property bool critical: card.urgency === 2
    readonly property bool materialIcon: card.icon.startsWith("material:")
    readonly property bool hasBody: card.body !== ""
    readonly property real swipeDistance: 110

    property bool swipedOut: false
    property bool swiped: false
    readonly property bool pressed: area.pressed && !area.drag.active

    signal closed()
    signal dismissed()
    signal activated()
    signal hoverToggled(bool hovering)
    signal finished()

    width: card.cardWidth
    height: card.cardHeight

    property real enter: 0
    NumberAnimation on enter {
        from: 0
        to: 1
        duration: 240
        easing.type: Easing.OutCubic
    }

    function beginLeave() {
        card.hoverToggled(false)
        if (card.swipedOut) {
            stuck.stop()
            card.finished()
        } else {
            stuck.restart()
            exit.restart()
        }
    }

    onLeavingChanged: if (card.leaving) card.beginLeave()
    Component.onCompleted: if (card.leaving) card.beginLeave()
    Component.onDestruction: card.hoverToggled(false)

    SequentialAnimation {
        id: exit
        NumberAnimation {
            target: slide
            property: "x"
            to: card.width + 40
            duration: 190
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: {
                stuck.stop()
                card.finished()
            }
        }
    }

    NumberAnimation {
        id: settle
        target: slide
        property: "x"
        duration: 160
        easing.type: Easing.OutCubic
        onFinished: {
            if (card.swipedOut) {
                stuck.restart()
                card.dismissed()
            }
        }
    }

    Timer {
        id: stuck
        interval: 450
        onTriggered: card.finished()
    }

    Item {
        id: arrive
        anchors.fill: parent
        x: (1 - card.enter) * 64
        opacity: card.enter
        scale: 0.96 + 0.04 * card.enter
        transformOrigin: Item.Right

        Item {
            id: slide
            width: parent.width
            height: parent.height
            opacity: 1 - Math.min(1, Math.abs(x) / (card.cardWidth * 0.75))

            GlassPane {
                id: pane
                anchors.fill: parent
                deep: true
                continuous: false
                radius: 26
                tint: area.containsMouse ? Qt.darker(Glass.tintDeep, 0.92) : Glass.tintDeep
                scale: card.pressed ? 0.985 : 1
                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
            }

            // Subtle critical accent bar on the left edge.
            Rectangle {
                visible: card.critical
                x: 2
                y: 18
                width: 4
                height: card.height - 36
                radius: 2
                color: Glass.red
            }

            // Icon container.
            Rectangle {
                id: iconBox
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                width: 56
                height: 56
                radius: 16
                color: card.critical ? Qt.alpha(Glass.red, 0.24) : Glass.fill

                ClippingRectangle {
                    anchors.centerIn: parent
                    width: 40
                    height: 40
                    radius: 10
                    color: "transparent"
                    visible: card.icon !== "" && !card.materialIcon

                    Image {
                        anchors.fill: parent
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
                        source: card.materialIcon ? "" : card.icon
                    }
                }

                GlassIcon {
                    anchors.centerIn: parent
                    size: 28
                    visible: card.materialIcon || card.icon === ""
                    color: card.critical ? Glass.warnInk : Glass.ink
                    name: card.materialIcon ? card.icon.substring(9) : "notifications_active"
                }
            }

            // App label + now marker.
            GlassText {
                x: 88
                y: 15
                width: card.width - 88 - 64
                elide: Text.ElideRight
                size: Glass.textSmall
                soft: true
                strong: true
                textFormat: Text.PlainText
                text: card.app
                color: card.critical ? Glass.warnInk : Glass.inkSoft
            }

            Row {
                anchors { right: parent.right; rightMargin: 18 }
                y: 15
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: card.critical ? Glass.red : Glass.blue
                }

                GlassText {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Glass.textSmall
                    soft: true
                    text: Glass.t("now", "vừa xong")
                }
            }

            GlassText {
                x: 88
                y: card.hasBody ? 36 : 44
                width: card.width - 88 - 18
                elide: Text.ElideRight
                strong: true
                size: 16
                textFormat: Text.PlainText
                text: card.title
            }

            GlassText {
                x: 88
                y: 60
                width: card.width - 88 - 18
                visible: card.hasBody
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                size: Glass.textSmall
                soft: true
                textFormat: Text.PlainText
                text: card.body
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        enabled: !card.leaving && !card.swipedOut
        drag.target: slide
        drag.axis: Drag.XAxis
        drag.minimumX: -card.width
        drag.maximumX: card.width

        onContainsMouseChanged: card.hoverToggled(area.containsMouse)

        onPressed: {
            settle.stop()
            card.swiped = false
        }

        onReleased: {
            const dx = slide.x
            card.swiped = Math.abs(dx) > 4
            if (Math.abs(dx) >= card.swipeDistance) {
                card.swipedOut = true
                settle.duration = 140
                settle.to = dx > 0 ? card.width : -card.width
                settle.restart()
            } else if (dx !== 0) {
                settle.duration = 160
                settle.to = 0
                settle.restart()
            }
        }

        onClicked: mouse => {
            if (card.swiped)
                return
            if (mouse.button === Qt.RightButton)
                card.dismissed()
            else if (mouse.button === Qt.MiddleButton)
                card.closed()
            else
                card.activated()
        }
    }
}
