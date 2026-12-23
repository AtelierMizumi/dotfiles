import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.glass

// Gemini Live-style blurred color aura behind DayPanel's compact player card.
// Runs pw-record FFT strictly while visible && playing && !Glass.reduced.
Item {
    id: root
    property string artUrl: ""
    property bool playing: false
    property real radius: 30
    readonly property bool active: root.visible && root.playing && !Glass.reduced

    // Dynamic palette lifted from the album art; falls back to Gemini Live tones.
    ColorQuantizer {
        id: quantizer
        source: root.artUrl !== "" ? root.artUrl : ""
        depth: 3
        rescaleSize: 48
    }

    function liftColor(c, fallback, hueShift) {
        if (!c)
            return fallback
        const baseHue = c.hsvHue < 0 ? 0.58 : c.hsvHue
        const h = (baseHue + (hueShift || 0) + 1.0) % 1.0
        const s = Math.max(0.68, Math.min(0.96, c.hsvSaturation * 1.25))
        const v = Math.max(0.92, Math.min(1.0, c.hsvValue * 1.18))
        return Qt.hsva(h, s, v, 1)
    }

    readonly property var palette: {
        const defaults = [
            Qt.rgba(0.26, 0.52, 0.96, 1), // blue
            Qt.rgba(0.14, 0.76, 0.88, 1), // cyan
            Qt.rgba(0.61, 0.45, 0.80, 1), // violet
            Qt.rgba(0.85, 0.40, 0.44, 1)  // rose
        ]
        const found = Array.from(quantizer.colors ?? [])
        if (found.length === 0)
            return defaults
        const score = c => c.hsvSaturation * (0.4 + c.hsvValue)
        found.sort((a, b) => score(b) - score(a))
        // Spread hues slightly so monochrome blue covers still separate cleanly over the blue glass panel.
        return [
            liftColor(found[0], defaults[0], 0.0),
            liftColor(found[1] ?? found[0], defaults[1], -0.07),
            liftColor(found[2] ?? found[0], defaults[2], 0.11),
            liftColor(found[3] ?? found[1] ?? found[0], defaults[3], 0.22)
        ]
    }

    property color color0: root.palette[0]
    property color color1: root.palette[1]
    property color color2: root.palette[2]
    property color color3: root.palette[3]
    Behavior on color0 { ColorAnimation { duration: 400 } }
    Behavior on color1 { ColorAnimation { duration: 400 } }
    Behavior on color2 { ColorAnimation { duration: 400 } }
    Behavior on color3 { ColorAnimation { duration: 400 } }

    property real bass: 0
    property real mid: 0
    property real treble: 0
    property real energy: root.active ? 1 : 0
    property real elapsed: 0
    Behavior on energy { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

    // Audio FFT stream runs ONLY while popup is visible and playing.
    Process {
        running: root.active
        command: ["python3", Directories.script("audio/audio-levels.py")]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(/\s+/)
                if (parts.length !== 3)
                    return
                const b = parseFloat(parts[0])
                const m = parseFloat(parts[1])
                const t = parseFloat(parts[2])
                if (!isNaN(b)) root.bass = b
                if (!isNaN(m)) root.mid = m
                if (!isNaN(t)) root.treble = t
            }
        }
        onRunningChanged: {
            if (!running) {
                root.bass = 0
                root.mid = 0
                root.treble = 0
            }
        }
    }

    FrameAnimation {
        running: root.active || root.energy > 0.01
        onTriggered: root.elapsed += frameTime * (0.9 + root.mid * 0.9)
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.energy > 0.005
        property vector2d size: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        property real radius: root.radius
        property real cornerPower: Glass.power
        property real time: root.elapsed
        property real bass: root.bass
        property real mid: root.mid
        property real treble: root.treble
        property real energy: root.energy
        property color color0: root.color0
        property color color1: root.color1
        property color color2: root.color2
        property color color3: root.color3
        fragmentShader: Qt.resolvedUrl("../../../common/glass/aura.frag.qsb")
    }
}
