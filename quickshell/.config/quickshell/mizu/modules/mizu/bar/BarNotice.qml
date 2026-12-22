import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.widgets

// One-line notification pill living inside the bar's reserved strip (never covers windows).
// Shows [icon] App: Summary — Body for ~4000 ms, then collapses back to the unread count.
// Critical notifications stay visible until clicked. Respects DND & fullscreen via `quiet`.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)

    property string app: ""
    property string summary: ""
    property string body: ""
    property string iconName: ""
    property bool critical: false
    property bool quiet: false
    property bool showing: false
    property real maxWidth: 420

    signal opened()

    function present(info) {
        if (!info)
            return
        app = String(info.app || "")
        summary = String(info.summary || "")
        body = String(info.body || "")
        iconName = String(info.icon || "")
        critical = info.critical === true
        if (quiet && !critical)
            return
        showing = true
        if (critical)
            hideTimer.stop()
        else
            hideTimer.restart()
    }

    function dismiss() {
        hideTimer.stop()
        showing = false
    }

    Timer {
        id: hideTimer
        interval: 4000
        onTriggered: if (!root.critical) root.showing = false
    }

    readonly property string lineText: {
        const who = root.app !== "" ? root.app : ""
        const msg = [root.summary, root.body].filter(s => s !== "").join(" — ")
        if (who !== "" && msg !== "")
            return who + ": " + msg
        return msg !== "" ? msg : who
    }

    visible: showing || width > 1
    implicitWidth: showing ? Math.min(maxWidth, Math.max(120, contentRow.implicitWidth + 28)) : 0
    implicitHeight: mt.pillHeight + mt.shadowOffset
    width: implicitWidth
    height: implicitHeight
    opacity: showing ? 1 : 0
    scale: showing ? 1 : 0.94
    clip: true

    Behavior on implicitWidth {
        NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.45 }
    }
    Behavior on opacity {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on scale {
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: mt.shadowOffset
        radius: height / 2
        color: root.critical ? Qt.rgba(0.62, 0.07, 0.22, 1) : (mt.dark ? Qt.rgba(0.09, 0.10, 0.13, 1) : Qt.rgba(0.07, 0.07, 0.09, 1))
        border.width: 1
        border.color: root.critical ? Qt.rgba(1, 0.4, 0.5, 0.55) : Qt.rgba(1, 1, 1, 0.14)
        antialiasing: true

        Row {
            id: contentRow
            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: 11
                color: Qt.rgba(1, 1, 1, 0.16)

                MaterialIcon {
                    anchors.centerIn: parent
                    name: root.critical ? "priority_high" : "notifications_active"
                    size: 14
                    color: Qt.rgba(1, 1, 1, 1)
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(60, root.maxWidth - 52))
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.lineText
                color: Qt.rgba(1, 1, 1, 1)
                font.family: mt.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.dismiss()
                root.opened()
            }
        }
    }
}
