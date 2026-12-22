import QtQuick
import qs.modules.common.widgets
import qs.modules.mizu.phone

// Heads-up notification card dropping down at the top of QuickPanelFace.
Item {
    id: alertCard

    required property var mt
    property var alertEntry: null
    property bool alertShown: false

    signal alertActivated()
    signal alertDismissRequested(var key)
    signal alertClicked(var key)

    readonly property var e: alertCard.alertEntry
    readonly property bool critical: e !== null && e.urgency === 2
    readonly property bool shellIcon: e !== null && e.icon.startsWith("material:")

    property real reveal: alertCard.alertShown ? 1 : 0
    property real pop: 0

    x: 47
    y: 84 - (1 - reveal) * 44
    width: 560
    height: 112
    visible: reveal > 0.001
    opacity: Math.min(1, reveal * 1.6)
    scale: (0.94 + 0.06 * reveal) * (1 + 0.04 * pop)
    transformOrigin: Item.Top

    Behavior on reveal {
        NumberAnimation {
            duration: alertCard.alertShown ? 300 : 200
            easing.type: alertCard.alertShown ? Easing.OutBack : Easing.InCubic
            easing.overshoot: 1.4
        }
    }

    onAlertEntryChanged: {
        if (alertCard.alertShown && alertCard.reveal > 0.5)
            popAnim.restart()
    }

    NumberAnimation {
        id: popAnim
        target: alertCard
        property: "pop"
        from: 1
        to: 0
        duration: 340
        easing.type: Easing.OutQuad
    }

    onYChanged: PanelActivity.touch()

    // Hard shadow
    Rectangle {
        x: alertCard.mt.quickFlat ? 0 : 5
        y: 4
        width: parent.width
        height: parent.height
        radius: 34
        color: alertCard.mt.pLineShadow
        antialiasing: true
    }

    Rectangle {
        anchors.fill: parent
        radius: 34
        color: alertCard.mt.pSurface
        border.width: alertCard.critical ? 5 : 3
        border.color: alertCard.mt.pLine
        antialiasing: true
    }

    Item {
        id: alertIcon
        x: 22
        width: 64
        height: 64
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            visible: !alertCard.shellIcon
            anchors.fill: parent
            radius: width / 2
            color: alertCard.mt.pSurface
            antialiasing: true
        }

        ShellBadge {
            anchors.centerIn: parent
            size: 58
            visible: alertCard.shellIcon
            glyph: alertCard.shellIcon ? alertCard.e.icon.substring(9) : ""
        }

        Image {
            anchors.centerIn: parent
            width: parent.width
            height: width
            visible: alertCard.e !== null && alertCard.e.icon !== "" && !alertCard.e.icon.startsWith("material:")
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(Math.ceil(width * 3), Math.ceil(width * 3))
            source: alertCard.e !== null && !alertCard.e.icon.startsWith("material:") ? alertCard.e.icon : ""
        }

        MaterialIcon {
            anchors.centerIn: parent
            size: parent.width - 10
            visible: alertCard.e === null || alertCard.e.icon === ""
            name: "notifications_active"
        }
    }

    Text {
        x: 104
        y: 12
        width: 340
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: alertCard.e !== null ? alertCard.e.app : ""
        color: alertCard.mt.pInkSub
        font.family: alertCard.mt.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
    }

    Text {
        x: parent.width - 26 - width
        y: 12
        width: 70
        horizontalAlignment: Text.AlignRight
        text: "now"
        color: alertCard.mt.pInkSub
        font.family: alertCard.mt.fontFamily
        font.pixelSize: 15
        font.weight: Font.Medium
    }

    Text {
        x: 104
        y: 31
        width: 434
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: alertCard.e !== null ? alertCard.e.title : ""
        color: alertCard.mt.pInk
        font.family: alertCard.mt.fontFamily
        font.pixelSize: 23
        font.weight: Font.ExtraBold
        font.styleName: alertCard.mt.fontStyleBold
    }

    Text {
        x: 104
        y: 61
        width: 434
        visible: text !== ""
        textFormat: Text.PlainText
        text: alertCard.e !== null ? alertCard.e.body : ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        lineHeight: 0.92
        color: alertCard.mt.pInk
        font.family: alertCard.mt.fontFamily
        font.pixelSize: 17
    }

    Timer {
        id: hoverOpen
        interval: 1000
        onTriggered: {
            if (alertCard.alertShown)
                alertCard.alertActivated()
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: alertCard.alertShown
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: {
            if (containsMouse)
                hoverOpen.restart()
            else
                hoverOpen.stop()
        }
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && alertCard.e !== null)
                alertCard.alertDismissRequested(alertCard.e.key)
            else if (mouse.button === Qt.LeftButton && alertCard.e !== null)
                alertCard.alertClicked(alertCard.e.key)
            else
                alertCard.alertActivated()
        }
    }
}
