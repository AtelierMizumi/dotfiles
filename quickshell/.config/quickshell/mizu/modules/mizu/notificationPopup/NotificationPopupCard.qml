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

    property real cardWidth: 380
    property real cardHeight: 96

    readonly property bool critical: card.urgency === 2
    readonly property alias blurRegion: pane.blurRegion
    readonly property alias glass: pane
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
        onXChanged: pane.moved()

        Item {
            id: slide
            width: parent.width
            height: parent.height
            opacity: 1 - Math.min(1, Math.abs(x) / (card.cardWidth * 0.75))
            onXChanged: pane.moved()

            GlassPane {
                id: pane
                anchors.fill: parent
                deep: true
                radius: 30
                tint: area.containsMouse ? Qt.lighter(Glass.tintDeep, 1.25) : Glass.tintDeep
            }

            // Icon container.
            Rectangle {
                id: iconBox
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                width: 52
                height: 52
                radius: 26
                color: card.critical ? Glass.red : Glass.fill

                ClippingRectangle {
                    anchors.centerIn: parent
                    width: 32
                    height: 32
                    radius: 8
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
                    color: Glass.ink
                    name: card.materialIcon ? card.icon.substring(9) : "notifications_active"
                }
            }

            GlassText {
                x: 84
                y: said.y - 24
                width: card.width - x - when.width - 30
                strong: true
                textFormat: Text.PlainText
                text: card.title
            }

            GlassText {
                id: said
                x: 84
                y: lineCount > 1 ? 38 : 48          // one line: the pair stands in the middle
                width: card.width - x - 20
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                size: Glass.textSmall
                soft: true
                // Without a text of its own it says who sent it.
                textFormat: Text.PlainText
                text: card.hasBody ? card.body : card.app
            }

            GlassText {
                id: when
                anchors { right: parent.right; rightMargin: 20 }
                y: said.y - 22
                size: Glass.textSmall
                soft: true
                width: Math.min(implicitWidth, 110)
                textFormat: Text.PlainText
                text: card.hasBody ? card.app : ""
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
