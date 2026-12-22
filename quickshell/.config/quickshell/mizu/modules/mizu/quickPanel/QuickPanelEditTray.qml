import QtQuick
import qs.modules.common.widgets
import qs.modules.mizu.phone

// Edit mode add tray covering the notifications card: column-count selector
// and scrollable catalog of unplaced QuickTiles.
Rectangle {
    id: editTray

    required property var mt
    required property real cardY
    required property real cardHeight
    required property bool editing
    required property int tileColumns
    required property var unplacedTiles
    required property bool canAdd
    required property var togglesRef
    required property real visibleBottomLeft
    required property real visibleBottomRight
    required property real visibleExtra
    required property real listBottomPad

    signal tileColumnsRequested(int columns)
    signal tileAddRequested(string id)

    x: 40
    y: editTray.cardY
    width: 575
    height: editTray.cardHeight

    readonly property real shownH: Math.max(0, Math.min(height,
        Math.min(editTray.visibleBottomLeft, editTray.visibleBottomRight) - y))
    readonly property real reachH: Math.max(0, Math.min(height,
        editTray.visibleBottomLeft + editTray.visibleExtra - y))

    radius: 41
    color: editTray.mt.pSurface
    border.width: 3
    border.color: editTray.mt.pLine
    clip: true
    opacity: editTray.editing ? 1 : 0
    visible: opacity > 0.01

    Behavior on opacity {
        NumberAnimation {
            duration: 160
        }
    }

    // Nothing behind the tray (the notification cards) should react while it's up.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    // Columns: the most buttons a row may hold, 1-5, whatever their size.
    Item {
        id: columnsRow
        x: 27
        y: 30
        width: 520
        height: 44

        Text {
            id: columnsLabel
            anchors.verticalCenter: parent.verticalCenter
            text: "Columns"
            color: editTray.mt.pInk
            font.family: editTray.mt.fontFamily
            font.pixelSize: 18
            font.weight: Font.ExtraBold
            font.styleName: editTray.mt.fontStyleBold
        }

        Row {
            anchors.left: columnsLabel.right
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Repeater {
                model: [1, 2, 3, 4, 5]

                delegate: Rectangle {
                    id: chip
                    required property int modelData

                    readonly property bool current: editTray.tileColumns === modelData
                    readonly property bool allowed: editTray.togglesRef.canColumns(modelData)

                    width: 46
                    height: 40
                    radius: 20
                    color: chip.current ? editTray.mt.accentMint : editTray.mt.pSurfaceDivider
                    border.width: 3
                    border.color: editTray.mt.pLine
                    opacity: chip.allowed || chip.current ? 1 : 0.4
                    antialiasing: true

                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: chip.modelData
                        color: chip.current ? editTray.mt.colBorder : editTray.mt.pInk
                        font.family: editTray.mt.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.ExtraBold
                        font.styleName: editTray.mt.fontStyleBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: chip.allowed && !chip.current
                        cursorShape: Qt.PointingHandCursor
                        onClicked: editTray.tileColumnsRequested(chip.modelData)
                    }
                }
            }
        }
    }

    WheelScroll { scroller: trayScroll }
    Flickable {
        id: trayScroll
        x: 27
        y: columnsRow.y + columnsRow.height + 10
        width: 520

        readonly property bool noteUp: editTray.unplacedTiles.length > 0 && !editTray.canAdd
        height: Math.max(0, (noteUp ? editTray.shownH - 68 : editTray.reachH - 14) - y)
        bottomMargin: noteUp ? 0 : Math.max(0, editTray.reachH - editTray.shownH) + editTray.listBottomPad
        onContentYChanged: PanelActivity.touch()
        contentWidth: width
        contentHeight: trayFlow.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        Flow {
            id: trayFlow
            width: trayScroll.width
            spacing: 4

            Repeater {
                model: editTray.unplacedTiles

                delegate: Item {
                    required property string modelData

                    width: 100
                    height: 118
                    opacity: editTray.canAdd ? 1 : 0.4

                    QuickToggle {
                        flatShadow: editTray.mt.quickFlat
                        kind: "round"
                        anchors.horizontalCenter: parent.horizontalCenter
                        hoverLights: editTray.canAdd
                        enabled: editTray.canAdd
                        icon: editTray.togglesRef.tileIcon(modelData)
                        onClicked: editTray.tileAddRequested(modelData)
                    }

                    Text {
                        y: 80
                        x: 2
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        lineHeight: 0.9
                        text: editTray.togglesRef.tileName(modelData)
                        color: editTray.mt.pInk
                        font.family: editTray.mt.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold
                        font.styleName: editTray.mt.fontStyleBold
                    }
                }
            }
        }
    }

    // Scrollbar for the list (only when there's more than fits)
    Rectangle {
        visible: trayScroll.visibleArea.heightRatio < 1
        x: 555
        y: trayScroll.y + trayScroll.visibleArea.yPosition * trayScroll.height
        width: 6
        height: Math.max(30, trayScroll.visibleArea.heightRatio * trayScroll.height)
        radius: 3
        color: editTray.mt.pSurfaceRing
        antialiasing: true
    }

    Text {
        visible: editTray.unplacedTiles.length === 0
        x: 27
        y: columnsRow.y + columnsRow.height + 24
        width: 520
        wrapMode: Text.WordWrap
        text: "Every button is on the panel. Remove one to see it here."
        color: editTray.mt.pInk
        opacity: 0.67
        font.family: editTray.mt.fontFamily
        font.pixelSize: 18
    }

    Text {
        visible: editTray.unplacedTiles.length > 0 && !editTray.canAdd
        x: 27
        y: editTray.shownH - 60
        width: 520
        wrapMode: Text.WordWrap
        text: "The panel is full. Remove a button to make room."
        color: editTray.mt.pInk
        opacity: 0.67
        font.family: editTray.mt.fontFamily
        font.pixelSize: 18
    }
}
