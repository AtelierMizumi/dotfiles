import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.common.glass

// Three panes with real blur, one on each layer the shell uses, over a wallpaper full of fine detail
// (scripts/dev/blur-proof.sh). `ipc call proof place|clear` switches them.
ShellRoot {
    id: root
    property bool on: false
    property string stirred: ""
    property real tick: 0
    FrameAnimation { running: root.stirred !== ""; onTriggered: root.tick = (root.tick + 1) % 200 }

    IpcHandler {
        target: "proof"
        function place(): void { root.on = true }
        function clear(): void { root.on = false }
        function stir(what: string): void { root.stirred = what }      // "wall", "pane" or "": what changes on every frame
    }

    PanelWindow {
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "mizu-wallpaper"
        exclusionMode: ExclusionMode.Ignore
        anchors { left: true; right: true; top: true; bottom: true }
        Image { id: wall; x: root.stirred === "wall" ? -root.tick : 0; width: parent.width + 400; height: parent.height; source: "file://" + Quickshell.env("PROOF_WALL"); fillMode: Image.Tile; smooth: false }
    }

    component Proof: PanelWindow {
        id: win
        required property rect box
        required property real radius
        property bool pill: false
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { left: true; right: true; top: true; bottom: true }
        mask: Region {}
        BackgroundEffect.blurRegion: root.on ? pane.blurRegion : null
        GlassPane { id: pane; visible: root.on; x: win.box.x; y: win.box.y; width: win.box.width; height: win.box.height; radius: win.radius; continuous: !win.pill
            Rectangle { visible: root.stirred === "pane"; x: 20 + root.tick; y: 12; width: 16; height: 16; color: "white" }
        }
    }

    Proof { WlrLayershell.layer: WlrLayer.Top; WlrLayershell.namespace: "mizu-bar"; box: Qt.rect(100, 10, 430, 42); radius: 21; pill: true }
    Proof { WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "mizu-oneplus"; box: Qt.rect(700, 200, 356, 300); radius: Glass.radiusPanel }
    Proof { WlrLayershell.layer: WlrLayer.Background; WlrLayershell.namespace: "mizu-weathercard"; box: Qt.rect(100, 300, 392, 176); radius: Glass.radiusCard }
}
