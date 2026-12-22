import QtQuick
import Quickshell
import qs.services

// niri's keyboard layouts, for the bar's layout pill (KeyboardLayoutIndicator.qml).
// Reads the shared event stream already maintained by NiriWorkspaces / Compositor,
// avoiding an extra `niri msg -j event-stream` child process per bar instance.
Scope {
    id: root

    property bool wanted: false

    readonly property string code: root.wanted ? Compositor.keyboardLayoutCode : ""

    function next() {
        Compositor.action("switch-layout", "next")
    }
}
