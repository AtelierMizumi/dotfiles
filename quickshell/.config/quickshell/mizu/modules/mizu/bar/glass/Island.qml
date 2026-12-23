import QtQuick
import qs.modules.common.glass

// One island of the glass bar. Its x and width never change while it is there; a click makes it grow away from the
// screen's edge into its panel and the next one lets it back. `head` is the line that always shows.
Item {
    id: root

    property string side: ""
    property bool atBottom: false            // the bar is on the bottom edge: grow upwards
    property real home: 10                 // the resting line's distance from that edge
    property real unit: 1
    property Component head
    property Component body
    property bool open: false              // what is wanted; GlassBar sets it once the window has room
    readonly property bool grown: root.extra > 0 || root.open
    readonly property alias headItem: headHost.item
    readonly property alias bodyItem: bodyHost.item
    readonly property alias blurRegion: pane.blurRegion
    readonly property real share: root.goal > 0 ? Math.max(0, Math.min(1, root.extra / root.goal)) : 0

    readonly property int lineHeight: 34
    property real extra: 0
    property real goal: 0
    signal closed()
    onXChanged: pane.moved()
    onYChanged: pane.moved()
    function moved() { pane.moved() }

    visible: width > 0
    height: lineHeight + Math.round(extra)
    y: atBottom ? (parent ? parent.height : 0) - home - height : home

    onOpenChanged: {
        grow.stop()
        if (open) {
            bodyHost.wanted = true
            // It settles its height now and keeps it until it is opened again.
            if (bodyHost.item)
                bodyHost.item.prepare()
            goal = bodyHost.item ? bodyHost.item.implicitHeight : 0
        }
        if (Glass.reduced) {
            extra = open ? goal : 0
            if (!open)
                root.closed()
            return
        }
        grow.from = extra
        grow.to = open ? goal : 0
        grow.duration = open ? Glass.openMs : Glass.closeMs
        grow.easing.type = open ? Easing.OutBack : Easing.OutCubic
        grow.easing.overshoot = Glass.overshoot
        grow.start()
    }
    function fitGoal(nextGoal) {
        if (!root.open || nextGoal === root.goal)
            return
        grow.stop()
        root.goal = nextGoal
        if (Glass.reduced) {
            root.extra = nextGoal
            return
        }
        grow.from = root.extra
        grow.to = nextGoal
        grow.duration = nextGoal > root.extra ? Glass.openMs : Glass.closeMs
        grow.easing.type = nextGoal > root.extra ? Easing.OutBack : Easing.OutCubic
        grow.easing.overshoot = Glass.overshoot
        grow.start()
    }
    Connections {
        target: bodyHost.item
        ignoreUnknownSignals: true
        function onImplicitHeightChanged() {
            if (root.open && bodyHost.item)
                root.fitGoal(bodyHost.item.implicitHeight)
        }
    }
    NumberAnimation { id: grow; target: root; property: "extra"; onFinished: if (!root.open) root.closed() }

    GlassPane {
        id: pane
        anchors.fill: parent
        unit: root.unit
        radius: 17 + 11 * root.share
        // More text, darker glass: from the resting tint to a panel's.
        tint: Qt.alpha(Glass.base, Glass.restAlpha + (Glass.deepAlpha - Glass.restAlpha) * root.share)

        MouseArea { anchors.fill: parent; enabled: root.grown; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

        Item {
            anchors.fill: parent
            clip: root.grown

            Loader {
                id: bodyHost
                // Built the first time and then kept: building it again would stall the first frames of every opening.
                property bool wanted: false
                active: wanted
                visible: root.grown
                sourceComponent: root.body
                width: root.width
                y: root.atBottom ? 0 : root.lineHeight
                opacity: root.open ? 1 : 0
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation { duration: root.open && !Glass.reduced ? 90 : 0 }
                        NumberAnimation { duration: root.open ? Glass.fadeMs : 90 }
                    }
                }
            }
            Loader {
                id: headHost
                sourceComponent: root.head
                active: root.width > 0
                width: root.width
                height: root.lineHeight
                y: root.atBottom ? parent.height - height : 0
            }
        }
    }
}
