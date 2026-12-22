import QtQuick
import qs.services

// Lightweight dot-matrix spectrum strip (no shader compilation required, zero idle churn).
// Acquires SpectrumService only while visible and playing; dims smoothly when `calm` < 1.
Item {
    id: root

    property bool active: false
    property real calm: 1
    property int columns: 10
    property int rows: 5
    property color onColor: Qt.rgba(1, 1, 1, 1)
    property color offColor: Qt.rgba(1, 1, 1, 0.22)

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

    implicitWidth: columns * 4 - 1
    implicitHeight: rows * 4 - 1

    Row {
        anchors.centerIn: parent
        spacing: 1

        Repeater {
            model: root.columns

            delegate: Column {
                id: col
                required property int index
                readonly property int bandIdx: Math.min(31, Math.floor(index * 32 / Math.max(1, root.columns)))
                readonly property real level: root.active ? (SpectrumService.bands[bandIdx] ?? 0) * root.calm : 0
                spacing: 1

                Repeater {
                    model: root.rows

                    delegate: Rectangle {
                        required property int index
                        readonly property real threshold: (root.rows - index - 0.5) / root.rows
                        width: 3
                        height: 3
                        radius: 1.5
                        color: col.level >= threshold ? root.onColor : root.offColor
                    }
                }
            }
        }
    }
}
