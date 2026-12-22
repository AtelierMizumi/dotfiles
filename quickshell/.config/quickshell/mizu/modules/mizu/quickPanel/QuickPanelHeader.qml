import QtQuick
import QtQuick.Effects
import qs.modules.common.widgets

// Top header overlay of QuickPanelFace: clock/date, network speed, circular avatar,
// user@host label, and Settings / Refresh / Edit icon buttons.
Item {
    id: header

    required property var mt
    required property color placeholderGrey
    required property real renderScale
    required property color bannerInkLeft
    required property color bannerInkRight

    property string clockText: "00:00AM"
    property string dateText: "Sun, 20  Sep"
    property real downloadBps: 0
    property real uploadBps: 0
    property string userName: "user"
    property string hostName: "host"
    property url avatarSource: ""
    property var avatarFraming: null
    property bool wallOn: false
    property bool alertOnly: false
    property bool editing: false

    readonly property bool avatarHovered: !alertOnly && (avatarArea.containsMouse || avatarFrameKey.hovered || avatarRemoveArea.containsMouse)

    readonly property real headerX: 329
    readonly property real headerPitch: 89

    signal avatarPickRequested()
    signal avatarFrameRequested()
    signal avatarResetRequested()
    signal panelCloseRequested()
    signal settingsRequested()
    signal refreshRequested()
    signal editToggled()

    width: 654
    height: 362

    // ===== clock + date =====
    Column {
        x: 67
        y: 36
        spacing: -7

        Text {
            text: header.clockText
            color: header.bannerInkLeft
            font.family: header.mt.fontFamily
            font.pixelSize: 24
            font.weight: Font.ExtraBold
            font.styleName: header.mt.fontStyleBold
        }

        Text {
            text: header.dateText
            color: header.bannerInkLeft
            font.family: header.mt.fontFamily
            font.pixelSize: 20
        }
    }

    // ===== internet speed =====
    function formatRate(bps) {
        if (bps >= 1048576)
            return (bps / 1048576).toFixed(1) + " MB/s"
        if (bps >= 1024)
            return Math.round(bps / 1024) + " KB/s"
        return Math.round(bps) + " B/s"
    }

    Column {
        id: speedBlock
        x: 654 - 67 - width
        y: 38
        width: 150
        spacing: -2

        Item {
            width: speedBlock.width
            height: downText.implicitHeight

            MaterialIcon {
                id: downIcon
                name: "arrow_downward"
                size: 20
                weight: 600
                color: header.bannerInkRight
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                id: downText
                anchors.right: downIcon.left
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                text: header.formatRate(header.downloadBps)
                color: header.bannerInkRight
                font.family: header.mt.fontFamily
                font.pixelSize: 20
                font.weight: Font.ExtraBold
                font.styleName: header.mt.fontStyleBold
            }
        }

        Item {
            width: speedBlock.width
            height: upText.implicitHeight

            MaterialIcon {
                id: upIcon
                name: "arrow_upward"
                size: 20
                weight: 600
                color: header.bannerInkRight
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                id: upText
                anchors.right: upIcon.left
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                text: header.formatRate(header.uploadBps)
                color: header.bannerInkRight
                font.family: header.mt.fontFamily
                font.pixelSize: 20
            }
        }
    }

    // ===== avatar + user@host =====
    Item {
        id: avatar
        x: 67
        y: 208
        width: 120
        height: 120

        // The picture (and its mask / placeholder / hover tint) stops this
        // far inside the outer edge, so its soft anti-aliased rim sits UNDER
        // the 3px ring instead of poking out past it. Bigger = tighter.
        readonly property real imgInset: 2

        Rectangle {
            anchors.fill: parent
            anchors.margins: avatar.imgInset
            radius: width / 2
            color: header.placeholderGrey
            visible: avatarImage.status !== Image.Ready
            antialiasing: true
        }

        MaterialIcon {
            name: "account_circle"
            size: 24
            anchors.centerIn: parent
            visible: avatarImage.status !== Image.Ready && !header.avatarHovered
        }

        // Framed like the banner (PanelImages.framingFor("avatar")), decoded at 2x.
        FramedImage {
            id: avatarImage
            anchors.fill: parent
            anchors.margins: avatar.imgInset
            source: header.avatarSource
            framing: header.avatarFraming
            decodeScale: 2
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.ceil(width * header.renderScale * 2),
                                       Math.ceil(height * header.renderScale * 2))
        }

        Item {
            id: avatarMask
            anchors.fill: parent
            anchors.margins: avatar.imgInset
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(Math.ceil(width * header.renderScale * 2),
                                       Math.ceil(height * header.renderScale * 2))

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "black"
                antialiasing: true
            }
        }

        MultiEffect {
            anchors.fill: parent
            anchors.margins: avatar.imgInset
            source: avatarImage
            maskEnabled: true
            maskSource: avatarMask
            visible: avatarImage.status === Image.Ready
        }

        // Hover: a light tint and a pencil, like the banner
        Rectangle {
            anchors.fill: parent
            anchors.margins: avatar.imgInset
            radius: width / 2
            color: header.mt.pLine
            opacity: header.avatarHovered ? 0.14 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 120
                }
            }
            antialiasing: true
        }

        MaterialIcon {
            name: "stylus"
            size: 28
            anchors.centerIn: parent
            opacity: header.avatarHovered ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 120
                }
            }
        }

        // The white ring around it
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 3
            border.color: header.mt.pRingWhite
            antialiasing: true
        }

        MouseArea {
            id: avatarArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                header.avatarPickRequested()
                header.panelCloseRequested()
            }
        }

        // On hover, with a picture: Frame it (which part shows), bottom-left.
        QuickPanelFaceKey {
            id: avatarFrameKey
            mt: header.mt
            visible: avatarImage.status === Image.Ready && header.avatarHovered
            x: -6
            y: avatar.height - height + 2
            size: 40
            icon: "crop"
            onClicked: {
                header.panelCloseRequested()
                header.avatarFrameRequested()
            }
        }

        Rectangle {
            id: avatarRemove
            property bool armed: false
            visible: avatarImage.status === Image.Ready && header.avatarHovered
            onVisibleChanged: if (!visible) armed = false
            x: avatar.width - width - 2
            y: avatar.height - height - 2
            width: armed ? avatarRemoveLabel.implicitWidth + 28 + 6 : 28
            height: 28
            radius: height / 2
            color: armed ? header.mt.accentCyan : header.mt.pLine
            opacity: avatarRemoveArea.containsMouse || armed ? 1 : 0.8
            antialiasing: true

            Behavior on opacity {
                NumberAnimation {
                    duration: 120
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }

            Row {
                anchors.centerIn: parent
                spacing: 4

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: avatarRemove.armed ? "delete" : "close"
                    size: 16
                    fill: 1
                    color: avatarRemove.armed ? header.mt.colBorder : "white"
                }

                Text {
                    id: avatarRemoveLabel
                    anchors.verticalCenter: parent.verticalCenter
                    visible: avatarRemove.armed
                    text: "Remove?"
                    color: header.mt.colBorder
                    font.family: header.mt.fontFamily
                    font.pixelSize: 16 - 3
                    font.weight: Font.ExtraBold
                    font.styleName: header.mt.fontStyleBold
                }
            }

            Timer {
                interval: 3000
                running: avatarRemove.armed
                onTriggered: avatarRemove.armed = false
            }

            MouseArea {
                id: avatarRemoveArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (avatarRemove.armed) {
                        avatarRemove.armed = false
                        header.avatarResetRequested()
                    } else {
                        avatarRemove.armed = true
                    }
                }
            }
        }
    }

    Text {
        x: 67
        y: 331
        // Stops at 321 beside the header buttons; a long name is cut with "...".
        width: 254
        elide: Text.ElideRight
        text: header.userName + "@" + header.hostName
        color: header.wallOn ? header.mt.onPicture : header.mt.pInk
        style: header.wallOn ? Text.Outline : Text.Normal
        styleColor: Qt.rgba(0.10, 0.10, 0.22, 0.85)
        font.family: header.mt.fontFamily
        font.pixelSize: 20
    }

    // ===== Settings / Refresh / Edit =====
    QuickToggle {
        flatShadow: header.mt.quickFlat
        kind: "square"
        x: header.headerX
        y: 276
        hoverLights: true
        icon: "settings"
        onClicked: header.settingsRequested()
    }

    QuickToggle {
        flatShadow: header.mt.quickFlat
        kind: "square"
        x: header.headerX + header.headerPitch
        y: 276
        hoverLights: true
        icon: "refresh"
        onClicked: header.refreshRequested()
    }

    QuickToggle {
        flatShadow: header.mt.quickFlat
        kind: "square"
        x: header.headerX + header.headerPitch * 2
        y: 276
        hoverLights: true
        on: header.editing
        icon: "stylus"
        onClicked: header.editToggled()
    }
}
