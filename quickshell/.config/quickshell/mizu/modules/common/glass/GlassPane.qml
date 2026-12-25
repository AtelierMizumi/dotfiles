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
//
// The blur is the compositor's (ext-background-effect), which cuts it with a mask of whole pixels. `blurRegion` therefore
// ends one pixel inside the lit edge: scripts/dev/blur-proof.sh checks this in niri on the Top, Overlay and Background layers.
Item {
    id: root

    default property alias content: inner.data
    property real radius: Glass.radiusCard
    property bool deep: false                 // panels: darker, for more text
    property bool continuous: true            // corners that ease into the straight part; off for pills and circles
    property color tint: root.deep ? Glass.tintDeep : Glass.tint
    property real unit: 1                     // how much the pane is scaled on its way to the window
    readonly property alias blurRegion: region

    readonly property real ratio: Screen.devicePixelRatio
    // A pill's ends are half circles: easing them would flatten the sides.
    readonly property bool eased: root.continuous && root.radius < Math.min(root.width, root.height) / 2 - 0.5
    readonly property var blur: M.blurInset(root.width, root.height, root.radius, root.eased)

    // A Region follows its own item only. When the pane is moved without changing its size, by itself or by something it
    // stands in, the mask has to be told, or the blur stays behind. Whoever moves an ancestor calls this.
    function moved() { region.changed() }
    onXChanged: root.moved()
    onYChanged: root.moved()

    ShaderEffect {
        id: glass

        readonly property real cornerRadius: root.radius
        readonly property real cornerPower: root.eased ? Glass.power : 2
        readonly property real rimWidth: 1
        readonly property size paneSize: Qt.size(width, height)
        readonly property color tintA: root.tint
        readonly property color tintB: root.tint.a < 1 ? Qt.darker(root.tint, 1.12) : root.tint      // solid ones are flat
        readonly property color rimColor: Glass.rim

        width: M.snapUp(root.width, root.ratio)
        height: M.snapUp(root.height, root.ratio)
        visible: width > 0 && height > 0
        blending: true
        fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
    }

    Item { id: blurBox; x: root.blur.x; y: root.blur.y; width: root.blur.width; height: root.blur.height }
    Region { id: region; item: blurBox; radius: Math.round(root.blur.radius * root.unit) }

    Item { id: inner; anchors.fill: parent }
}
