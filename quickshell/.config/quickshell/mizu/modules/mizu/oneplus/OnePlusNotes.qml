import QtQuick
import Quickshell.Widgets
import qs.modules.common.glass
import qs.modules.common.widgets

// The notifications, newest first. A click opens one (or clears it, when its app offers nothing to open); a drag to
// the side clears it.
Item {
    id: root

    required property var phone
    property string clock: ""
    property string day: ""
    readonly property var entries: phone.notificationSource.entries
    readonly property bool scrolls: list.contentHeight > list.height

    function ago(time) {
        const min = Math.floor((phone.now - time) / 60000)
        if (min < 1)
            return OneLook.t("now", "vừa xong")
        if (min < 60)
            return min + OneLook.t("m", " phút")
        return min < 1440 ? Math.floor(min / 60) + OneLook.t("h", " giờ") : Math.floor(min / 1440) + OneLook.t("d", " ngày")
    }

    OneClock { id: time; x: 24; y: 58; text: root.clock; size: 40 }
    OneText {
        anchors { left: time.right; leftMargin: 12; baseline: time.baseline }
        text: root.day
        color: OneLook.inkSoft
    }

    OneGlass {
        anchors { right: parent.right; rightMargin: 20 }
        y: 76
        width: clearText.implicitWidth + 30
        height: 34
        radius: 17
        visible: root.entries.length > 0
        onTapped: root.phone.notificationSource.clearAll()
        OneText { id: clearText; anchors.centerIn: parent; text: OneLook.t("Clear all", "Xoá hết"); size: 13 }
    }

    OneText {
        visible: root.entries.length === 0
        anchors.centerIn: parent
        text: OneLook.t("No notifications", "Không có thông báo")
        size: 17
        color: OneLook.inkSoft
    }

    WheelScroll { anchors.fill: list; scroller: list }

    ListView {
        id: list
        x: 16
        y: 134
        width: 388
        height: parent.height - 134 - 24
        clip: true
        spacing: 10
        bottomMargin: 40
        interactive: root.scrolls
        model: root.entries

        delegate: Item {
            id: row
            required property var modelData
            readonly property bool glyph: modelData.icon.startsWith("material:")

            width: 388
            height: card.height

            OneGlass {
                id: card
                width: 388
                height: Math.max(82, words.implicitHeight + 32)
                radius: 28
                lively: false
                opacity: 1 - Math.min(1, Math.abs(x) / 260)

                Rectangle {
                    x: 16
                    y: 16
                    width: 50
                    height: 50
                    radius: 16
                    color: row.glyph || row.modelData.icon === "" ? OneLook.active : OneLook.tile
                    GlassIcon {
                        anchors.centerIn: parent
                        visible: row.glyph || row.modelData.icon === ""
                        name: row.glyph ? row.modelData.icon.substring(9) : "notifications"
                        size: 27
                        color: OneLook.ink
                    }
                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: 38
                        height: 38
                        radius: 10
                        color: "transparent"
                        visible: !row.glyph && row.modelData.icon !== ""
                        Image {
                            anchors.fill: parent
                            source: parent.visible ? row.modelData.icon : ""
                            sourceSize { width: 76; height: 76 }
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                }

                Column {
                    id: words
                    x: 80
                    y: 16
                    width: 290
                    spacing: 2
                    Item {
                        width: parent.width
                        height: title.implicitHeight
                        OneText { id: title; width: parent.width - when.implicitWidth - 10; textFormat: Text.PlainText; text: row.modelData.title; size: 16; strong: true }
                        OneText { id: when; anchors.right: parent.right; y: 3; text: root.ago(row.modelData.time); size: 12; color: OneLook.inkFaint }
                    }
                    OneText {
                        width: parent.width
                        visible: text !== ""
                        textFormat: Text.PlainText
                        text: row.modelData.body
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        color: OneLook.inkSoft
                    }
                    OneText {
                        width: parent.width
                        visible: row.modelData.app !== "" && row.modelData.app !== row.modelData.title
                        textFormat: Text.PlainText
                        text: row.modelData.app
                        size: 12
                        color: OneLook.inkFaint
                    }
                }

                Behavior on x { enabled: !hit.drag.active; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: hit
                anchors.fill: parent
                drag { target: card; axis: Drag.XAxis; threshold: 12 }
                onReleased: {
                    if (Math.abs(card.x) > 120)
                        root.phone.notificationSource.dismiss(row.modelData.key)
                    else
                        card.x = 0
                }
                onCanceled: card.x = 0
                onClicked: {
                    if (root.phone.notificationSource.activate(row.modelData.key))
                        root.phone.close()
                    else
                        root.phone.notificationSource.dismiss(row.modelData.key)
                }
            }
        }
    }
}
