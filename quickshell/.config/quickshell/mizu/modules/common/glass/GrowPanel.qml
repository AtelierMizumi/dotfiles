import QtQuick
import "GrowMath.js" as M

// A panel that grows out of what was pressed and goes back into it. It is the only way a box changes its size here.
// Lay it over the area it may use; positions are in this item's coordinates.
//
//   GrowPanel { id: side; anchors.fill: parent }
//   side.openFrom(tile, content, height => GrowMath.beside(..., height, ...))
//   side.close()
//
// Opened again, sent elsewhere or closed on the way, it goes on from where it is at that moment.
Item {
    id: root

    readonly property alias pane: pane
    readonly property bool shown: state_.phase !== "away"
    readonly property bool open: state_.phase === "open"
    property Item source: null                 // what it came out of; dim it while `shown`
    property bool fromRight: false             // the content keeps to the right edge while the panel grows leftwards
    property real endRadius: Glass.radiusPanel
    readonly property var now: M.mix(state_.from, state_.to, state_.t)
    signal closed()

    QtObject {
        id: state_
        property string phase: "away"          // away | open | closing
        property real t: 1
        property var from: ({ x: 0, y: 0, width: 0, height: 0 })
        property var to: ({ x: 0, y: 0, width: 0, height: 0 })
        property real fromRadius: 0
        property real toRadius: 0
    }

    function rectOf(item) {
        const p = item.mapToItem(root, 0, 0)
        return { x: p.x, y: p.y, width: item.width, height: item.height }
    }

    function go(to, radius, opening) {
        const start = root.now, startRadius = pane.radius
        run.stop()
        state_.from = start
        state_.fromRadius = startRadius
        state_.to = to
        state_.toRadius = radius
        if (Glass.reduced) {
            state_.t = 1
            if (!opening)
                root.finish()
            return
        }
        state_.t = 0
        run.duration = opening ? Glass.openMs : Glass.closeMs
        run.easing.type = opening ? Easing.OutBack : Easing.OutCubic
        run.easing.overshoot = Glass.overshoot
        run.start()
    }

    // `place(height)` says where the panel goes once the content's height is known.
    function openFrom(item, content, place) {
        if (state_.phase === "away") {
            const r = root.rectOf(item)
            state_.from = state_.to = r
            state_.fromRadius = state_.toRadius = Math.min(r.width, r.height) / 2
            state_.t = 1
        }
        root.source = item
        body.sourceComponent = content
        state_.phase = "open"
        body.shownAt = false
        reveal.restart()
        root.go(place(body.item ? body.item.implicitHeight : 0), root.endRadius, true)
    }

    // The content changed its own height because of something the user did in it.
    function refit(place) {
        if (state_.phase === "open")
            root.go(place(body.item ? body.item.implicitHeight : 0), root.endRadius, true)
    }

    function close() {
        if (state_.phase !== "open")
            return
        state_.phase = "closing"
        body.shownAt = false
        reveal.stop()
        const r = root.source ? root.rectOf(root.source) : root.now
        root.go(r, Math.min(r.width, r.height) / 2, false)
    }

    function finish() {
        state_.phase = "away"
        body.sourceComponent = null
        root.source = null
        root.closed()
    }

    NumberAnimation {
        id: run
        target: state_
        property: "t"
        from: 0
        to: 1
        onFinished: if (state_.phase === "closing") root.finish()
    }
    Timer { id: reveal; interval: Glass.reduced ? 0 : 90; onTriggered: body.shownAt = true }

    GlassPane {
        id: pane
        deep: true
        visible: root.shown
        x: root.now.x
        y: root.now.y
        width: root.now.width
        height: root.now.height
        radius: Math.max(0, state_.fromRadius + (state_.toRadius - state_.fromRadius) * state_.t)

        // A click on the panel is not a click beside it.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

        Item {
            anchors.fill: parent
            clip: true

            Loader {
                id: body
                property bool shownAt: false
                // Full size from the start: the panel uncovers it, nothing inside is squeezed.
                width: state_.phase === "closing" ? state_.from.width : state_.to.width
                height: item ? item.implicitHeight : 0
                x: root.fromRight ? pane.width - width : 0
                opacity: shownAt ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: body.shownAt ? Glass.fadeMs : 90 } }
            }
        }
    }
}
