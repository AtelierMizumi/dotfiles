import QtQuick
import qs.services

// Low-profile tapered dot-matrix spectrum strip (14px tall by default so it never
// overflows a 36px bar pill). Acquires SpectrumService only while visible & playing.
Item {
    id: root

    property bool active: false
    property real calm: 1
    property int columns: 12
    property int rows: 4
    property real dotSize: 2.5
    property real dotGapX: 1.5
    property real dotGapY: 1.3
    property color onColor: Qt.rgba(1, 1, 1, 0.92)
    property color offColor: Qt.rgba(1, 1, 1, 0.14)
    property color peakColor: Qt.rgba(0.96, 0.19, 0.18, 1) // OnePlus red peak dot

    readonly property bool engaged: root.visible && root.active
    property bool holding: false

    function syncConsumer() {
        if (root.engaged && !root.holding) {
            SpectrumService.acquire()
            root.holding = true
        } else if (!root.engaged && root.holding) {
            SpectrumService.release()
            root.holding = false
        }
    }

    onEngagedChanged: syncConsumer()
    Component.onCompleted: syncConsumer()
    Component.onDestruction: {
        if (root.holding) {
            SpectrumService.release()
            root.holding = false
        }
    }

    implicitWidth: columns * dotSize + Math.max(0, columns - 1) * dotGapX
    implicitHeight: rows * dotSize + Math.max(0, rows - 1) * dotGapY

    Row {
        anchors.centerIn: parent
        spacing: root.dotGapX

        Repeater {
            model: root.columns

            delegate: Column {
                id: col
                required property int index
                readonly property real u: root.columns > 1 ? index / (root.columns - 1) : 0.5
                readonly property real envelope: 0.42 + 0.58 * Math.sin(u * Math.PI)
                readonly property int bandIdx: Math.min(31, Math.floor(u * 31))
                readonly property real rawLevel: root.active ? (SpectrumService.bands[bandIdx] ?? 0) * root.calm * envelope : 0
                property real smoothLevel: 0
                onRawLevelChanged: smoothLevel = rawLevel
                Behavior on smoothLevel {
                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                }
                spacing: root.dotGapY

                Repeater {
                    model: root.rows

                    delegate: Rectangle {
                        required property int index
                        readonly property int fromBottom: root.rows - 1 - index
                        readonly property real threshold: (fromBottom + 0.45) / root.rows
                        readonly property bool lit: col.smoothLevel >= threshold
                        readonly property bool isPeak: lit && fromBottom === root.rows - 1 && col.smoothLevel >= 0.78 && root.calm > 0.5
                        width: root.dotSize
                        height: root.dotSize
                        radius: root.dotSize / 2
                        color: isPeak ? root.peakColor : (lit ? root.onColor : root.offColor)
                        antialiasing: true
                        Behavior on color { ColorAnimation { duration: 90 } }
                    }
                }
            }
        }
    }
}
