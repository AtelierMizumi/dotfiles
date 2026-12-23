import QtQuick
import QtQuick.Window
import Quickshell
import "GlassMath.js" as M

// A pane of glass: tinted fill, rounded corner and lit border, drawn in one pass (glass.frag). Everything that looks like
// glass is one of these; nothing adds a border or a highlight line of its own.
//
//   GlassPane { width: 330; height: 42; radius: 21; Row { ... } }
//   BackgroundEffect.blurRegion: pane.blurRegion        (in the window, for real blur behind it)
//
// Put it on whole pixels: a pane that starts between two of them has a soft edge.
Item {
    id: root

    default property alias content: inner.data
    property real radius: Glass.radiusCard
    property bool deep: false                 // panels: darker, for more text
    property bool continuous: true            // corners that ease into the straight part; off for pills and circles
    property color tint: root.deep ? Glass.tintDeep : Glass.tint
    readonly property alias blurRegion: region

    readonly property real ratio: Screen.devicePixelRatio
    readonly property var blur: M.blurInset(root.width, root.height, root.radius)

    ShaderEffect {
        id: glass

        readonly property real cornerRadius: root.radius
        // A pill's ends are half circles: easing them would flatten the sides.
        readonly property real cornerPower: root.continuous && root.radius < Math.min(width, height) / 2 - 0.5 ? Glass.power : 2
        readonly property real rimWidth: 1
        readonly property size paneSize: Qt.size(width, height)
        readonly property color tintA: root.tint
        readonly property color tintB: Qt.darker(root.tint, 1.12)
        readonly property color rimColor: Glass.rim

        width: M.snapUp(root.width, root.ratio)
        height: M.snapUp(root.height, root.ratio)
        visible: width > 0 && height > 0
        blending: true
        fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
    }

    Item { id: blurBox; x: root.blur.x; y: root.blur.y; width: root.blur.width; height: root.blur.height }
    Region { id: region; item: blurBox; radius: root.blur.radius }

    Item { id: inner; anchors.fill: parent }
}
