import QtQuick
import Quickshell.Widgets

// A thick slider, 0 to 100, standing or lying. Press and drag to move relative to the current value (no jump on click).
Item {
    id: root

    property bool vertical: false
    property string icon: ""
    property color tone: Glass.blue
    property real value: 0
    property string caption: ""            // lying ones: at the right end
    property bool expandable: false
    signal moved(real percent)
    signal held()

    property real dragged: 0
    readonly property real shownValue: Math.max(0, Math.min(100, hit.dragging ? dragged : value))
    readonly property real level: shownValue / 100
    readonly property int thick: vertical ? width : height

    implicitWidth: vertical ? 84 : 316
    implicitHeight: vertical ? 180 : 50
    opacity: enabled ? 1 : 0.4

    function put(percent) { root.moved(Math.max(0, Math.min(100, percent))) }

    GlassPane { anchors.fill: parent; radius: root.thick / 2; continuous: false; tint: Glass.fill }
    ClippingRectangle {
        anchors.fill: parent
        radius: root.thick / 2
        color: "transparent"
        Rectangle {
            anchors.bottom: parent.bottom
            width: root.vertical ? parent.width : Math.round(parent.width * root.level)
            height: root.vertical ? Math.round(parent.height * root.level) : parent.height
            color: Glass.active
        }
    }

    // The glyph is coloured on the white part and white on the glass.
    readonly property bool covered: vertical ? height * level > glyph.size + 20 : width * level > glyph.size + 16
    GlassIcon {
        id: glyph
        size: root.vertical ? 30 : 22
        x: root.vertical ? (root.width - width) / 2 : 15
        y: root.vertical ? root.height - height - 22 : (root.height - height) / 2
        name: root.icon
        color: root.covered ? root.tone : Glass.ink
    }
    Slot {
        visible: root.caption !== "" && !root.vertical
        anchors { right: parent.right; rightMargin: 17; verticalCenter: parent.verticalCenter }
        width: 90
        align: Text.AlignRight
        text: root.caption
        strong: true
        ink: root.width * root.level > root.width - 40 ? Glass.activeInk : Glass.ink
    }
    FocusMark { shown: hit.activeFocus; radius: root.thick / 2 + 4 }

    MouseArea {
        id: hit
        property bool dragging: false
        property bool movedEnough: false
        property real pressX: 0
        property real pressY: 0
        property real pressValue: 0
        anchors.fill: parent
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        activeFocusOnTab: true
        cursorShape: Qt.PointingHandCursor

        function delta(mouse) {
            const px = root.vertical ? (pressY - mouse.y) : (mouse.x - pressX)
            const span = Math.max(1, root.vertical ? height : width)
            return { px: px, pct: 100 * px / span }
        }
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                if (root.expandable) root.held()
                return
            }
            pressX = mouse.x
            pressY = mouse.y
            pressValue = root.value
            root.dragged = root.value
            movedEnough = false
            dragging = true
        }
        onPositionChanged: mouse => {
            if (!dragging) return
            const d = delta(mouse)
            if (!movedEnough) {
                if (Math.abs(d.px) < 2) return
                movedEnough = true
            }
            root.dragged = Math.max(0, Math.min(100, pressValue + d.pct))
            root.put(root.dragged)
        }
        onReleased: {
            dragging = false
            movedEnough = false
        }
        onCanceled: {
            dragging = false
            movedEnough = false
        }
        onWheel: wheel => root.put(root.value + (wheel.angleDelta.y > 0 ? 5 : -5))
        Keys.onPressed: event => {
            const step = { [Qt.Key_Up]: 5, [Qt.Key_Right]: 5, [Qt.Key_Down]: -5, [Qt.Key_Left]: -5 }[event.key]
            if (step === undefined) return
            event.accepted = true
            root.put(root.value + step)
        }
        Accessible.role: Accessible.Slider
    }
}
