import QtQuick
import QtQuick.Effects
import QtQuick3D
import Quickshell
import Quickshell.Wayland
import qs.modules.common

// The phone's window: the 3D body, and the display laid over it once it stands still.
//
// Never hide this window: Qt Quick 3D 6.12 aborts when a window with a View3D is unmapped and mapped again. While the
// phone is away it sits on the lowest layer (so a fullscreen game can still be scanned out) and draws nothing; after
// a while OnePlusPhone.qml destroys it whole, and it never changes monitor.
PanelWindow {
    id: win

    required property var phone
    property int drawn: 0
    readonly property bool ready: drawn >= 3      // the first frames, drawn below the screen, are the slow ones
    readonly property bool shown: phone.open || body.y3 < height + 559 || !ready
    readonly property alias face: display

    Component.onCompleted: screen = phone.builtScreen     // once, not bound: see above

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: shown ? WlrLayer.Overlay : WlrLayer.Background
    WlrLayershell.namespace: "mizu-oneplus"
    WlrLayershell.keyboardFocus: phone.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { left: true; right: true; top: true; bottom: true }
    mask: Region { item: win.phone.open ? whole : none }

    Item { id: none }
    Item { id: whole; anchors.fill: parent }

    readonly property real k: Math.min(1.4, (height - 112) / 937)      // design units to pixels
    readonly property real restX: width - 28 - 220 * k                 // it stands at the right, beside the work
    readonly property real restY: height / 2 + 4

    FrameAnimation { running: !win.ready; onTriggered: win.drawn++ }

    QtObject {
        id: body

        readonly property bool up: win.phone.open && win.ready
        property real yaw: up ? 360 : 205             // it turns once, back to front, on its way up
        property real pitch: up ? 0 : 16
        property real roll: up ? 0 : -13
        property real y3: up ? win.restY : win.height + 560
        readonly property bool still: up && yaw === 360 && pitch === 0 && roll === 0 && y3 === win.restY
        onStillChanged: if (still) display.listen()

        Behavior on yaw { NumberAnimation { duration: body.up ? 900 : 420; easing.type: body.up ? Easing.OutQuint : Easing.InQuad } }
        Behavior on pitch { NumberAnimation { duration: 900; easing.type: Easing.OutQuint } }
        Behavior on roll { NumberAnimation { duration: 900; easing.type: Easing.OutQuint } }
        Behavior on y3 {
            NumberAnimation {
                duration: body.up ? 700 : 360
                easing { type: body.up ? Easing.OutBack : Easing.InCubic; overshoot: 0.55 }
            }
        }
    }

    MouseArea { anchors.fill: parent; onClicked: win.phone.close() }

    RectangularShadow {
        readonly property real side: Math.abs(Math.cos(body.yaw * Math.PI / 180))
        visible: win.shown
        width: (440 * side + 49 * (1 - side)) * win.k
        height: 937 * win.k
        x: win.restX - width / 2 + 4
        y: body.y3 - height / 2 + 16
        radius: 46
        blur: 54
        color: Qt.rgba(0, 0, 0, 0.42)
        rotation: -body.roll
    }

    View3D {     // centred on the resting phone, so at rest it is seen straight on
        width: 860 * win.k
        height: win.height
        x: win.restX - width / 2
        y: win.restY - height / 2
        visible: win.shown
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
            specularAAEnabled: true
            lightProbe: Texture { source: "file://" + Directories.asset("images/studio.hdr") }      // made by scripts/dev/make_studio.py
            probeExposure: 0.95
        }

        PerspectiveCamera {
            readonly property real dist: 2600
            z: dist
            clipNear: 100
            clipFar: 6000
            fieldOfView: 2 * Math.atan(win.height / 2 / dist) * 180 / Math.PI
        }
        DirectionalLight { eulerRotation: Qt.vector3d(-30, -28, 0); brightness: 0.55 }

        Node {
            y: win.restY - body.y3
            z: -24.5 * win.k
            scale: Qt.vector3d(win.k, win.k, win.k)
            eulerRotation: Qt.vector3d(body.pitch, 0, body.roll)
            OnePlusBody {
                eulerRotation.y: body.yaw
                view: (body.yaw - 180) * Math.PI / 180
                screen: body.still ? null : picture
            }
        }
    }

    // What the body wears. A copy, never the display itself: an item given to a 3D texture stops getting the mouse.
    ShaderEffectSource {
        id: picture
        x: -9000
        width: 420
        height: 917
        sourceItem: display
        live: win.shown && !body.still
        textureSize: Qt.size(840, 1834)
        mipmap: true
    }

    Item {       // the display itself, 1:1 once the phone stands still, so its text is pixel sharp
        x: body.still ? Math.round(win.restX - 210 * win.k) : -9000
        y: Math.round(win.restY - 458.5 * win.k)
        scale: win.k
        transformOrigin: Item.TopLeft
        OnePlusDisplay { id: display; phone: win.phone }
    }
}
