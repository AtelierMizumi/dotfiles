import QtQuick
import QtQuick.Effects
import QtQuick3D
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.mizu.settings
import "OnePlusSpin.js" as S

// The phone's window: the 3D body, and the display laid over it whenever it stands still and straight.
//
// The right button takes the phone in the hand: it turns freely, coasts, and stays as it is left. The wheel brings it
// closer. A double right click, Escape, or a tap on its display or beside it turns it back.
//
// Never hide this window: Qt Quick 3D 6.12 aborts when a window with a View3D is unmapped and mapped again. While the
// phone is away it sits on the lowest layer (so a fullscreen game can still be scanned out) and draws nothing; after
// a while OnePlusPhone.qml destroys it whole, and it never changes monitor.
PanelWindow {
    id: win

    required property var phone
    // Its display and Settings are drawn scaled and into 3D textures: glass text uses Qt's own rendering here.
    readonly property bool scaledText: true
    property int drawn: 0
    readonly property bool ready: OnePhones.body !== null && drawn >= 1      // warm up at least one frame before showing
    readonly property string openMotion: SettingsService.flag("motion.reduced") ? "instant" : (SettingsService.get("phone.openMotion") || "spin")
    readonly property bool instantOpen: openMotion === "instant"
    readonly property bool snappyOpen: openMotion === "snappy"
    readonly property bool shown: phone.open || body.y3 < height + 559 || !ready
    readonly property bool turned: S.angle(hand.q) > 0.01        // it is being looked at from another side
    readonly property bool wide: phone.place === "settings"  // Settings: it lies on its side
    readonly property alias face: display
    readonly property alias stage: stage

    Component.onCompleted: screen = phone.builtScreen     // once, not bound: see above

    readonly property int dispX: Math.round(win.restX - 210 * win.kUp)
    readonly property int dispY: Math.round(win.restY - 458.5 * win.kUp)
    readonly property int dispW: Math.round(420 * win.kUp)
    readonly property int dispH: Math.round(917 * win.kUp)
    readonly property bool mirrorLive: win.phone.open && !win.wide
        && PhoneLinkService.mirroring && PhoneLinkService.mirrorInPhone
    // The picture always stands as the panel does, so when the real phone is turned the drawn one turns with it.
    readonly property int lean: win.wide ? 90 : (!win.mirrorLive ? 0 : (PhoneLinkService.turn === 1 ? 90 : (PhoneLinkService.turn === 3 ? -90 : 0)))
    readonly property bool lying: win.lean !== 0
    onMirrorLiveChanged: listen()
    onLeanChanged: if (!win.wide) faceFront()

    // Lazy v4l2loopback capture: initialized only while scrcpy mirror mode is active.
    readonly property bool camWanted: win.mirrorLive && PhoneLinkService.sinkReady
    readonly property bool hasMirrorDevice: mirrorCamLoader.item ? mirrorCamLoader.item.hasDevice : false
    readonly property bool camActive: mirrorCamLoader.item ? mirrorCamLoader.item.camActive : false

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: shown ? WlrLayer.Overlay : WlrLayer.Background
    WlrLayershell.namespace: "mizu-oneplus"
    WlrLayershell.keyboardFocus: phone.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { left: true; right: true; top: true; bottom: true }
    // A click beside the phone puts it away, but the bar stays the bar's: one click there does what it says.
    mask: Region {
        item: win.phone.open ? stage : none
        Region { item: barStrip; intersection: Intersection.Subtract }
    }
    Item {
        id: barStrip
        readonly property bool there: SettingsService.flag("bar.visible") && !BarPositionService.vertical
        readonly property real room: win.lying ? win.height : win.restY - 468.5 * win.kUp      // never over the phone itself
        width: there ? win.width : 0
        height: there ? Math.round(Math.min(room, 60 * ShellScale.forScreen(win.screen))) : 0
        y: BarPositionService.position === "bottom" ? win.height - height : 0
    }

    readonly property real kUp: S.standing(height - 112, 937)      // design units to pixels, standing
    readonly property real kWide: Math.min((width - 150) / 937, (height - 150) / 440)
    readonly property real restX: lying ? width / 2 : width - 28 - 220 * kUp            // it stands at the right, beside the work,
    readonly property real handX: Math.max(width / 2, width - 40 - 500 * kUp)          // and comes out from there to be turned
    readonly property real restY: height / 2 + 4

    function faceFront() {
        coast.running = false
        if (!turned)
            return
        hand.from = hand.q
        hand.zoom = 1
        home.restart()
    }

    // Escape, or `ipc call phone back`: one step back.
    function stepBack() {
        if (side.openId !== "")
            side.hide()
        else if (turned)
            faceFront()
        else if (mirrorLive)
            phone.close()       // the keys are the real phone's; this one is the way out
        else if (phone.screenOff)
            phone.toggleScreen()
        else if (wide)
            phone.go("home")
        else
            display.back()
    }

    onWideChanged: { faceFront(); if (wide) wideLoader.wanted = true; listen() }
    function listen() {
        if (wide && wideLoader.item)
            wideLoader.item.forceActiveFocus()
        else if (mirrorLive)
            mirrorKeys.forceActiveFocus()
        else
            display.listen()
    }

    FrameAnimation { running: !win.ready && OnePhones.body !== null; onTriggered: win.drawn++ }

    // ===== where it is =====
    QtObject {
        id: body

        readonly property bool up: win.phone.open && win.ready
        readonly property bool openSnap: win.instantOpen && !win.turned && !win.wide && !win.lying
        property real yaw: up ? 360 : (win.instantOpen ? 360 : (win.snappyOpen ? 342 : 205))             // spin: turns once, back to front
        property real pitch: up ? 0 : (win.instantOpen ? 0 : (win.snappyOpen ? 4 : 16))
        property real roll: up ? win.lean : (win.instantOpen ? win.lean : (win.snappyOpen ? -3 : -13))
        property real size: win.lying ? win.kWide : win.kUp
        property real x3: win.turned && !win.lying ? win.handX : win.restX
        property real y3: up ? win.restY : win.height + 560
        readonly property bool still: up && !win.turned && yaw === 360 && pitch === 0 && y3 === win.restY && x3 === win.restX
            && roll === win.lean && size === (win.lying ? win.kWide : win.kUp)
        onStillChanged: if (still) win.listen()

        Behavior on yaw { enabled: !body.openSnap; NumberAnimation { duration: body.up ? (win.snappyOpen ? 220 : 900) : (win.snappyOpen ? 160 : 420); easing.type: body.up ? (win.snappyOpen ? Easing.OutCubic : Easing.OutQuint) : Easing.InQuad } }
        Behavior on pitch { enabled: !body.openSnap; NumberAnimation { duration: win.snappyOpen ? 220 : 900; easing.type: win.snappyOpen ? Easing.OutCubic : Easing.OutQuint } }
        Behavior on roll { NumberAnimation { duration: win.snappyOpen ? 200 : 620; easing.type: Easing.OutQuint } }
        Behavior on size { enabled: body.up; NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
        Behavior on x3 { enabled: body.up; NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
        Behavior on y3 {
            enabled: !body.openSnap
            NumberAnimation {
                duration: body.up ? (win.snappyOpen ? 200 : 700) : (win.snappyOpen ? 160 : 360)
                easing { type: body.up ? (win.snappyOpen ? Easing.OutCubic : Easing.OutBack) : Easing.InCubic; overshoot: 0.55 }
            }
        }
    }

    // ===== in the hand =====
    QtObject {
        id: hand
        property var q: S.FRONT
        property var from: S.FRONT
        property real back: 0
        property real vx: 0
        property real vy: 0
        property real zoom: 1
        readonly property real perPixel: 0.34      // degrees
        Behavior on zoom { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        onBackChanged: if (home.running) q = S.blend(from, S.FRONT, back)
    }
    NumberAnimation {
        id: home
        target: hand
        property: "back"
        from: 0
        to: 1
        duration: 520
        easing.type: Easing.OutCubic
        onFinished: hand.q = S.FRONT
    }
    FrameAnimation {
        id: coast
        running: false
        onTriggered: {
            const dt = Math.min(0.05, frameTime), slow = Math.exp(-2.6 * dt)
            hand.vx *= slow
            hand.vy *= slow
            hand.q = S.turn(hand.q, hand.vx * dt, hand.vy * dt, hand.perPixel)
            if (Math.hypot(hand.vx, hand.vy) < 14) {
                running = false
                if (S.angle(hand.q) < 9)
                    win.faceFront()
            }
        }
    }
    Connections {
        target: win.phone
        function onOpenChanged() {
            win.faceFront()
            win.side.hide()
            if (win.phone.open)
                Qt.callLater(win.listen)
        }
        function onScreenOffChanged() { win.side.hide() }
    }

    Item { id: none }

    Item {
        id: stage

        anchors.fill: parent

        DragHandler {
            property real lastX: 0
            property real lastY: 0
            acceptedButtons: Qt.RightButton
            target: null
            dragThreshold: 7      // less is a right click, which opens the list behind a tile
            grabPermissions: PointerHandler.CanTakeOverFromAnything
            enabled: win.phone.open
            onActiveChanged: {
                if (active) {
                    home.stop()
                    coast.running = false
                    lastX = 0
                    lastY = 0
                    hand.vx = 0
                    hand.vy = 0
                } else if (Math.hypot(hand.vx, hand.vy) > 90) {
                    coast.running = true
                } else if (S.angle(hand.q) < 9) {
                    win.faceFront()
                }
            }
            onActiveTranslationChanged: {
                if (!active)
                    return
                const dx = activeTranslation.x - lastX, dy = activeTranslation.y - lastY
                lastX = activeTranslation.x
                lastY = activeTranslation.y
                hand.vx = centroid.velocity.x
                hand.vy = centroid.velocity.y
                hand.q = S.turn(hand.q, dx, dy, hand.perPixel)
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            enabled: win.turned
            onDoubleTapped: win.faceFront()
        }
        WheelHandler {
            enabled: win.turned
            onWheel: event => hand.zoom = Math.max(0.7, Math.min(1.7, hand.zoom * Math.exp(event.angleDelta.y / 900)))
        }

        // Beside the phone; and the phone itself while it is turned.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: win.turned ? Qt.OpenHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
                if (!win.turned)
                    return
                const hit = win.touched(mouse.x, mouse.y)
                if (hit === "power" || hit === "slider")
                    sideKeys.press(hit, 0, 0)
                else if (hit === "volume-up" || hit === "volume-down")
                    sideKeys.press("volume", 0, hit === "volume-up" ? 1 : -1)
                else if (hit === "flash")
                    lamp.on = !lamp.on
                else if (hit === "" || hit === "display")
                    win.faceFront()
            }
            onReleased: sideKeys.release(false)
            onCanceled: sideKeys.release(true)
            onClicked: mouse => { if (!win.turned && !home.running) win.phone.close() }
        }

        RectangularShadow {
            readonly property real across: Math.abs(Math.cos(body.yaw * Math.PI / 180))
            visible: opacity > 0 && win.shown && win.ready
            opacity: win.turned ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 260 } }
            width: (440 * across + 49 * (1 - across)) * body.size
            height: 937 * body.size
            x: body.x3 - width / 2 + 4
            y: body.y3 - height / 2 + 16
            radius: 46
            blur: 54
            color: Qt.rgba(0, 0, 0, 0.42)
            rotation: -body.roll
        }

        View3D {     // it goes along with the phone, which is so always seen from straight ahead
            id: view

            width: win.lying || Math.abs(body.roll) > 1 ? win.width : Math.min(win.width, 1190 * win.kUp)
            height: win.height
            x: Math.round(body.x3 - width / 2)
            y: Math.round(win.restY - height / 2)
            visible: win.shown
            // Until its meshes and shaders are ready it is drawn in place but too faint to see: out of view nothing
            // would be built, and the first visible frame would stand still.
            opacity: win.ready ? 1 : 0.004
            environment: SceneEnvironment {
                backgroundMode: SceneEnvironment.Transparent
                antialiasingMode: SceneEnvironment.MSAA
                antialiasingQuality: SceneEnvironment.Medium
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
                y: win.ready ? win.restY - body.y3 : 0
                z: -(OnePhones.body ? OnePhones.body.front : 0) * body.size
                scale: Qt.vector3d(1, 1, 1).times(body.size * hand.zoom)
                rotation: Qt.quaternion(hand.q[0], hand.q[1], hand.q[2], hand.q[3])
                Node {
                    eulerRotation: Qt.vector3d(body.pitch, 0, body.roll)
                    OnePlusBody {
                        id: phone3d
                        eulerRotation.y: body.yaw
                        model: OnePhones.body
                        folder: OnePhones.folder
                        finish: OnePhones.finish
                        shine: S.point(hand.q, [0, 0, 1])[0] * 70 + (body.yaw - 180) * 0.5
                        screen: body.still ? null : (win.mirrorLive ? mirrorPicture : (body.roll > 45 && wideLoader.item ? widePicture : picture))
                        sideways: !win.mirrorLive && body.roll > 45 && wideLoader.item !== null
                        power: sideKeys.power
                        volume: sideKeys.volume
                        slider: sideKeys.slider
                        lamp: lamp.on
                        Behavior on slider { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        // What the body wears. Copies, never the screens themselves: an item given to a 3D texture stops getting the mouse.
        readonly property real dpr: win.screen ? win.screen.devicePixelRatio : 1
        ShaderEffectSource {
            id: picture
            x: -9000
            width: 420
            height: 917
            sourceItem: display
            live: win.shown && !body.still && !win.mirrorLive
            textureSize: Qt.size(Math.max(420, Math.round(420 * win.kUp * stage.dpr)), Math.max(917, Math.round(917 * win.kUp * stage.dpr)))
            mipmap: true
        }
        ShaderEffectSource {
            id: mirrorPicture
            x: -9000
            width: 420
            height: 917
            sourceItem: mirrorFeed
            live: win.mirrorLive && !body.still
            textureSize: Qt.size(840, 1834)
            mipmap: true
        }
        ShaderEffectSource {
            id: widePicture
            x: -9000
            width: 917
            height: 420
            sourceItem: wideLoader.item
            live: win.shown && !body.still && body.roll > 0
            textureSize: Qt.size(1834, 840)
            mipmap: true
        }

        // The live OnePlus 13 v4l2loopback feed: flat 1:1 when still, wrapped onto the 3D mesh when turned.
        Item {
            visible: !win.mirrorLive
            x: body.still && !win.wide ? Math.round(win.restX - 210 * win.kUp) : -9000
            y: Math.round(win.restY - 458.5 * win.kUp)
            scale: win.kUp
            transformOrigin: Item.TopLeft
            OnePlusDisplay { id: display; phone: win.phone; keys: sideKeys }
        }

        ClippingRectangle {
            id: mirrorFeed
            readonly property bool here: body.still && win.mirrorLive
            // about its middle, so it can lie down; standing, its corner is on a whole pixel
            x: !here ? -9000 : (win.lying ? Math.round(win.restX) - 210 : win.dispX + 210 * (win.kUp - 1))
            y: win.lying ? Math.round(win.restY) - 458.5 : win.dispY + 458.5 * (win.kUp - 1)
            rotation: here ? -win.lean : 0
            width: 420
            height: 917
            radius: 30
            color: "black"
            scale: here ? body.size : 1

            Loader {
                id: mirrorCamLoader
                anchors.fill: parent
                active: win.mirrorLive
                sourceComponent: Item {
                    id: camHost
                    readonly property bool hasDevice: camHost.mirrorDevice !== null
                    readonly property bool camActive: phoneCam.active

                    MediaDevices {
                        id: mediaDevices
                    }
                    readonly property var mirrorDevice: {
                        const list = mediaDevices.videoInputs
                        for (let i = 0; i < list.length; i++) {
                            const dev = list[i]
                            const id = String(dev.id || "")
                            const desc = String(dev.description || "")
                            if (id.includes("video10") || desc.includes("OnePlus13"))
                                return dev
                        }
                        return null
                    }
                    property bool camOpen: false
                    property bool camSeen: false
                    property int camTries: 0
                    function syncWanted() {
                        camOpen = false
                        camSeen = false
                        camTries = 0
                        if (win.camWanted)
                            camTimer.restart()
                        else
                            camTimer.stop()
                    }
                    Component.onCompleted: syncWanted()
                    Connections {
                        target: win
                        function onCamWantedChanged() { camHost.syncWanted() }
                    }
                    function aimCamera() {
                        if (camHost.mirrorDevice === null)
                            return
                        phoneCam.cameraDevice = camHost.mirrorDevice
                        const yuv420p = 13                      // QVideoFrameFormat::Format_YUV420P
                        const format = camHost.mirrorDevice.videoFormats.find(f => f.pixelFormat === yuv420p)
                        if (format !== undefined)
                            phoneCam.cameraFormat = format
                    }
                    Timer {
                        id: camTimer
                        interval: camHost.camOpen ? 2000 : 600
                        onTriggered: {
                            if (!camHost.camOpen) {
                                camHost.aimCamera()
                                camHost.camOpen = true
                                camHost.camTries++
                                restart()
                            } else if (!camHost.camSeen && camHost.camTries < 6) {
                                camHost.camOpen = false
                                restart()
                            }
                        }
                    }
                    Connections {
                        target: phoneVideo.videoSink
                        enabled: !camHost.camSeen
                        function onVideoFrameChanged() {
                            if (phoneVideo.videoSink.videoSize.width > 0)
                                camHost.camSeen = true
                        }
                    }
                    Camera {
                        id: phoneCam
                        readonly property bool onPhone: camHost.mirrorDevice !== null && String(cameraDevice.id) === String(camHost.mirrorDevice.id)
                        active: camHost.camOpen && win.camWanted && onPhone
                        onErrorOccurred: (err, errStr) => console.warn("phone camera:", errStr)
                    }
                    CaptureSession {
                        camera: phoneCam
                        videoOutput: phoneVideo
                    }
                    VideoOutput {
                        id: phoneVideo
                        anchors.fill: parent
                        // the frame and the glass differ by 1 %: filled whole, a press lands
                        // where the picture shows it
                        fillMode: VideoOutput.Stretch
                    }
                }
            }

            // Placeholder while scrcpy initializes the v4l2 stream.
            Text {
                anchors.centerIn: parent
                visible: !win.camActive
                text: !win.hasMirrorDevice
                    ? OneLook.t("No /dev/video10", "Chưa có /dev/video10")
                    : OneLook.t("Connecting video…", "Đang kết nối hình ảnh…")
                color: Qt.rgba(1, 1, 1, 0.72)
                font.pixelSize: 15
            }

            // The left button is the finger, a right click is Back, and the wheel scrolls.
            MouseArea {
                id: glass
                anchors.fill: parent
                enabled: mirrorFeed.here
                acceptedButtons: Qt.LeftButton
                property bool live: false       // this press goes out as it happens
                property bool moved: false
                property point down
                property double since: 0
                function lift() {
                    if (live)
                        PhoneLinkService.finger("u", mouseX / width, mouseY / height)
                    live = false
                    moved = false
                }
                onPressed: mouse => {
                    down = Qt.point(mouse.x, mouse.y)
                    since = Date.now()
                    live = PhoneLinkService.controlReady
                    if (live)
                        PhoneLinkService.finger("d", mouse.x / width, mouse.y / height)
                    mirrorKeys.forceActiveFocus()
                }
                onPositionChanged: moved = live
                onCanceled: lift()
                onReleased: mouse => {
                    if (live) {
                        lift()
                        return
                    }
                    // Whole, over adb. A press that stays put but lasts is a long press: a swipe that goes nowhere.
                    const ms = Date.now() - since
                    if (Math.hypot(mouse.x - down.x, mouse.y - down.y) < 10 && ms < 450)
                        PhoneLinkService.sendTap(mouse.x / width, mouse.y / height)
                    else
                        PhoneLinkService.sendSwipe(down.x / width, down.y / height, mouse.x / width, mouse.y / height, ms)
                }
                onWheel: wheel => PhoneLinkService.wheel(wheel.x / width, wheel.y / height, wheel.angleDelta.x / 120, wheel.angleDelta.y / 120)
                FrameAnimation {     // one move a frame, the newest
                    running: glass.moved
                    onTriggered: {
                        glass.moved = false
                        PhoneLinkService.finger("m", glass.mouseX / glass.width, glass.mouseY / glass.height)
                    }
                }
            }
            TapHandler {
                enabled: mirrorFeed.here
                acceptedButtons: Qt.RightButton
                onTapped: PhoneLinkService.sendKey("back")
            }
        }

        // While the picture is up the keyboard is the real phone's, except Escape.
        Item {
            id: mirrorKeys
            function pass(event, down) {
                event.accepted = true
                if (event.isAutoRepeat)
                    return
                if (event.key === Qt.Key_Escape) {
                    if (down)
                        win.stepBack()
                } else if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {
                    if (down) {             // the desktop's clipboard, so accents arrive as they are
                        PhoneLinkService.letGo()
                        PhoneLinkService.paste(Quickshell.clipboardText)
                    }
                } else if (event.nativeScanCode > 8) {
                    PhoneLinkService.typed(event.nativeScanCode - 8, down)      // Wayland counts evdev codes from 8
                }
            }
            Keys.onPressed: event => pass(event, true)
            Keys.onReleased: event => pass(event, false)
            onActiveFocusChanged: if (!activeFocus) PhoneLinkService.letGo()
        }

        // Quick 1-click exit back to the Control Center while the real phone fills the 3D bezel.
        Rectangle {
            visible: win.mirrorLive && body.still
            x: win.lying ? Math.round(win.restX - 458 * win.kWide) : Math.max(8, win.dispX - width - 14)
            y: win.lying ? Math.round(win.restY - 220 * win.kWide) - height - 10 : win.dispY + 12
            width: backLabel.implicitWidth + 24
            height: 28
            radius: 14
            color: Qt.rgba(0.08, 0.14, 0.28, 0.88)
            border.width: 1
            border.color: Qt.rgba(0.87, 0.92, 1, 0.45)

            Text {
                id: backLabel
                anchors.centerIn: parent
                text: OneLook.t("Exit phone view", "Về điều khiển 3D")
                color: "white"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: PhoneLinkService.setMirrorInPhone(false)
            }
        }

        // Settings, on the phone's side. Built on the first use and kept as long as the window.
        Item {
            readonly property real k: win.kWide * 420 / 760
            x: body.still && win.wide ? Math.round(win.restX - 458.5 * win.kWide) : -9000
            y: Math.round(win.restY - 210 * win.kWide)
            scale: k
            transformOrigin: Item.TopLeft
            Loader {
                id: wideLoader
                property bool wanted: false
                active: wanted
                sourceComponent: OnePlusSettings { phone: win.phone; showing: win.wide && win.phone.open; calm: body.still; density: win.kWide * 420 / 760 }
                onLoaded: win.listen()
            }
        }

        // The side keys while it stands: they are thin, so the place to press is wider than they are.
        Repeater {
            model: OnePhones.body && body.still && !win.lying ? ["power", "volume", "slider"].filter(k => phone3d.keys[k]) : []
            MouseArea {
                required property string modelData
                readonly property var at: phone3d.keys[modelData]
                width: 26 * win.kUp
                height: (at.length + 8) * win.kUp
                x: win.restX + at.side * 224 * win.kUp - width / 2
                y: win.restY - at.y * win.kUp - height / 2
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => sideKeys.press(modelData, 0, height / 2 - mouse.y)
                onReleased: sideKeys.release(false)
                onCanceled: sideKeys.release(true)
            }
        }
    }

    // The details of a tile, beside the phone and over everything else. Through the glass one sees the wallpaper, blurred.
    BackgroundEffect.blurRegion: details.shown ? details.pane.blurRegion : null
    readonly property alias side: details
    SidePanel {
        id: details
        anchors.fill: parent
        phone: win.phone
        rightEdge: Math.round(win.restX - 220 * win.kUp) - 22
        area: ({ x: 12, y: Math.round(win.restY - 468.5 * win.kUp), width: rightEdge - 12, height: Math.round(937 * win.kUp) })
    }
    onTurnedChanged: if (turned) side.hide()

    OnePlusKeys { id: sideKeys; phone: win.phone }
    QtObject { id: lamp; property bool on: false }
    // What of the phone is under the pointer: "" beside it, else a part's name. Keys are thin, so near is enough.
    function touched(x, y) {
        const px = x - view.x, py = y - view.y
        let first = ""
        for (const [dx, dy] of [[0, 0], [7, 0], [-7, 0], [0, 7], [0, -7]]) {
            const hit = view.pick(px + dx, py + dy)
            const name = hit.objectHit ? hit.objectHit.objectName : ""
            if (name === "volume")
                return hit.position.y >= hit.objectHit.pivot.y ? "volume-up" : "volume-down"
            if (name === "power" || name === "slider")
                return name
            if (dx === 0 && dy === 0)
                first = name
        }
        return first
    }
}
