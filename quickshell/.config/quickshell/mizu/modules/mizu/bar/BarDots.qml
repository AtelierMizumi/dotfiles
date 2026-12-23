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
    property color peakColor: Qt.rgba(0.96, 0.19, 0.18, 1) // kept for backwards compatibility

    readonly property bool engaged: root.visible && root.active
    property bool holding: false

    // Map columns across musical bands 0..24 using max-pooling so narrow peaks are never missed.
    function bandLevel(colIdx) {
        const bands = SpectrumService.bands
        if (!bands || bands.length === 0)
            return 0
        const maxBand = Math.min(bands.length - 1, 24)
        const start = Math.floor(colIdx * (maxBand + 1) / Math.max(1, root.columns))
        const end = Math.max(start + 1, Math.floor((colIdx + 1) * (maxBand + 1) / Math.max(1, root.columns)))
        let peak = 0
        for (let b = start; b <= Math.min(maxBand, end - 1); b++) {
            const v = bands[b] ?? 0
            if (v > peak)
                peak = v
        }
        return peak
    }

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
                readonly property real envelope: 0.72 + 0.28 * Math.sin(u * Math.PI)
                readonly property real beatLift: SpectrumService.beat ? 0.12 : 0
                readonly property real boosted: Math.min(1, Math.pow(root.bandLevel(index) * 1.22, 0.78) + beatLift)
                readonly property real rawLevel: root.active ? Math.min(1, boosted * root.calm * envelope) : 0
                property real smoothLevel: 0
                onRawLevelChanged: smoothLevel = rawLevel
                Behavior on smoothLevel {
                    NumberAnimation { duration: 38; easing.type: Easing.OutQuad }
                }
                spacing: root.dotGapY

                Repeater {
                    model: root.rows

                    delegate: Rectangle {
                        required property int index
                        readonly property int fromBottom: root.rows - 1 - index
                        readonly property real levelRows: col.smoothLevel * root.rows
                        readonly property real dotFill: Math.max(0, Math.min(1, levelRows - fromBottom))
                        readonly property real heightBoost: 0.74 + 0.26 * (fromBottom / Math.max(1, root.rows - 1))
                        readonly property real dotAlpha: dotFill > 0
                            ? (0.14 + (heightBoost - 0.14) * Math.pow(dotFill, 0.72))
                            : 0.14
                        width: root.dotSize
                        height: root.dotSize
                        radius: root.dotSize / 2
                        color: Qt.rgba(root.onColor.r, root.onColor.g, root.onColor.b, Math.min(1, dotAlpha))
                        antialiasing: true
                    }
                }
            }
        }
    }
}
