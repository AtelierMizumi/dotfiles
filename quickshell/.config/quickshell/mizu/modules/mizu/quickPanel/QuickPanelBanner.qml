import QtQuick
import QtQuick.Effects
import "../../common/functions/ImageMath.js" as IM
import "../../common/functions/CanvasBrightness.js" as CB
import qs.modules.common.widgets

// Top banner image of QuickPanelFace, with framing, brightness sampling for clock/speed ink,
// hover Change/Frame keys, and two-step remove badge.
Item {
    id: banner

    required property var mt
    required property color placeholderGrey
    required property real renderScale

    property url bannerSource: ""
    property var bannerFraming: null
    property bool alertOnly: false

    // ===== text colour over the banner =====
    property bool bannerDarkLeft: false
    property bool bannerDarkRight: false
    readonly property bool bannerHasImage: bannerImage.status === Image.Ready
    readonly property color bannerInkLeft: bannerHasImage
        ? (bannerDarkLeft ? mt.onPicture : mt.colBorder) : mt.pInk
    readonly property color bannerInkRight: bannerHasImage
        ? (bannerDarkRight ? mt.onPicture : mt.colBorder) : mt.pInk

    // The pointer is on the banner, or on one of the keys / the badge sitting on it.
    readonly property bool bannerHovered: !alertOnly && (bannerArea.containsMouse || bannerKeys.hovered || bannerRemoveArea.containsMouse)

    signal bannerPickRequested()
    signal bannerFrameRequested()
    signal bannerResetRequested()
    signal panelCloseRequested()

    x: 26
    y: 26
    width: 602
    height: 240

    // Empty look
    Rectangle {
        anchors.fill: parent
        color: banner.placeholderGrey
        topLeftRadius: 74
        topRightRadius: 74
        bottomLeftRadius: 50
        bottomRightRadius: 50
        visible: bannerImage.status !== Image.Ready
    }

    // The picture, framed (PanelImages.framingFor: which part shows) and cropped
    // into the same shape. Decoded at 2x the size it is drawn.
    FramedImage {
        id: bannerImage
        anchors.fill: parent
        source: banner.bannerSource
        framing: banner.bannerFraming
        decodeScale: 2
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(width * banner.renderScale * 2),
                                   Math.ceil(height * banner.renderScale * 2))
    }

    // Measures the banner's brightness under the clock/date and under the
    // speed readout. Invisible (opacity 0, never shown), 60x24 = the
    // banner at 1/10 size, so a paint costs next to nothing and only
    // happens when the picture changes.
    Canvas {
        id: bannerSampler
        width: 60
        height: 24
        opacity: 0
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate

        readonly property url src: bannerImage.status === Image.Ready ? bannerImage.source : ""
        // Measured again when the framing moves what is under the text.
        readonly property var framing: banner.bannerFraming

        onSrcChanged: {
            if (src.toString() !== "")
                loadImage(src)
        }
        onFramingChanged: requestPaint()
        onImageLoaded: requestPaint()

        onPaint: {
            if (src.toString() === "" || !isImageLoaded(src))
                return
            if (!(bannerImage.aspect > 0))
                return

            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            // Draw it the way the banner does: framed (zoomed and panned) to
            // cover the thumbnail, the overflow cut off.
            const f = banner.bannerFraming || {}
            const r = IM.drawRect(width, height, bannerImage.aspect * 1000, 1000, "crop",
                                  f.zoom === undefined ? 1 : f.zoom, f.panX || 0, f.panY || 0)
            ctx.drawImage(src, r.x, r.y, r.w, r.h)

            // Under the clock + date: banner x 41..191, y 10..60.
            // Under the speed readout: banner x 411..561, y 12..58.
            // Below ~0.30 the picture is dark enough that white text wins.
            const left = CB.brightness(ctx, 4, 1, 15, 5)
            const right = CB.brightness(ctx, 41, 1, 15, 5)
            if (left >= 0)
                banner.bannerDarkLeft = left < 0.30
            if (right >= 0)
                banner.bannerDarkRight = right < 0.30
        }
    }

    Item {
        id: bannerMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(width * banner.renderScale * 2),
                                   Math.ceil(height * banner.renderScale * 2))

        Rectangle {
            anchors.fill: parent
            color: "black"
            topLeftRadius: 74
            topRightRadius: 74
            bottomLeftRadius: 50
            bottomRightRadius: 50
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: bannerImage
        maskEnabled: true
        maskSource: bannerMask
        visible: bannerImage.status === Image.Ready
    }

    // Hover: a light tint and a pencil, so it's clear it can be changed
    Rectangle {
        anchors.fill: parent
        color: banner.mt.pLine
        opacity: banner.bannerHovered ? 0.14 : 0
        topLeftRadius: 74
        topRightRadius: 74
        bottomLeftRadius: 50
        bottomRightRadius: 50

        Behavior on opacity {
            NumberAnimation {
                duration: 120
            }
        }
    }

    MaterialIcon {
        name: "stylus"
        size: 32
        anchors.centerIn: parent
        // Only while there is no picture: with one, the Change / Frame keys say it.
        opacity: banner.bannerHovered && bannerImage.status !== Image.Ready ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 120
            }
        }
    }

    // Declared last in the banner, but the clock, avatar and buttons
    // that overlap it are declared after the banner itself, so they
    // still get their own clicks.
    MouseArea {
        id: bannerArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            banner.bannerPickRequested()
            banner.panelCloseRequested()
        }
    }

    // On hover, with a picture: Change it, or Frame it (which part shows).
    Row {
        id: bannerKeys
        readonly property bool hovered: changeKey.hovered || frameKey.hovered
        visible: bannerImage.status === Image.Ready && banner.bannerHovered
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.bottomMargin: 20
        spacing: 10

        QuickPanelFaceKey {
            id: changeKey
            mt: banner.mt
            icon: "image"
            text: "Change"
            onClicked: {
                banner.bannerPickRequested()
                banner.panelCloseRequested()
            }
        }

        QuickPanelFaceKey {
            id: frameKey
            mt: banner.mt
            icon: "crop"
            text: "Frame"
            onClicked: {
                banner.panelCloseRequested()
                banner.bannerFrameRequested()
            }
        }
    }

    // Two clicks to remove (the picture's stored copy is deleted, there is no
    // getting it back): the first arms the badge, which widens into "Remove?",
    // the second removes. Leaving it, or 3 s, disarms it.
    Rectangle {
        id: bannerRemove
        property bool armed: false
        visible: bannerImage.status === Image.Ready && banner.bannerHovered
        onVisibleChanged: if (!visible) armed = false
        x: banner.width - width - 24
        y: 84
        width: armed ? bannerRemoveLabel.implicitWidth + 32 + 6 : 32
        height: 32
        radius: height / 2
        color: armed ? banner.mt.accentCyan : banner.mt.pLine
        opacity: bannerRemoveArea.containsMouse || armed ? 1 : 0.8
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
                name: bannerRemove.armed ? "delete" : "close"
                size: 18
                fill: 1
                color: bannerRemove.armed ? banner.mt.colBorder : "white"
            }

            Text {
                id: bannerRemoveLabel
                anchors.verticalCenter: parent.verticalCenter
                visible: bannerRemove.armed
                text: "Remove?"
                color: banner.mt.colBorder
                font.family: banner.mt.fontFamily
                font.pixelSize: 18 - 3
                font.weight: Font.ExtraBold
                font.styleName: banner.mt.fontStyleBold
            }
        }

        Timer {
            interval: 3000
            running: bannerRemove.armed
            onTriggered: bannerRemove.armed = false
        }

        MouseArea {
            id: bannerRemoveArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (bannerRemove.armed) {
                    bannerRemove.armed = false
                    banner.bannerResetRequested()
                } else {
                    bannerRemove.armed = true
                }
            }
        }
    }
}
