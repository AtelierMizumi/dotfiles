//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.modules.common.glass

// Every glass part in its states, saved to $GALLERY_OUT by scripts/dev/glass-gallery.sh.
ShellRoot {
    FloatingWindow {
        id: win
        visible: true
        color: "#10278c"
        implicitWidth: 1200
        implicitHeight: 760

        Item {
            id: page
            anchors.fill: parent
            readonly property real ratio: Screen.devicePixelRatio

            Rectangle { anchors.fill: parent; color: "#10278c" }
            Image { anchors.fill: parent; source: Quickshell.env("GALLERY_WALL") ? "file://" + Quickshell.env("GALLERY_WALL") : ""; fillMode: Image.PreserveAspectCrop }

            GlassPane { x: 20; y: 20; width: 330; height: 42; radius: 21 }
            GlassPane { x: 370; y: 20; width: 430; height: 42; radius: 21 }
            GlassPane { x: 820; y: 20; width: 86; height: 86; radius: 43 }
            GlassPane { x: 20; y: 90; width: 392; height: 176 }
            GlassPane { x: 440; y: 90; width: 356; height: 300; radius: Glass.radiusPanel; deep: true }
            GlassPane { x: 930; y: 20; width: 9; height: 60; radius: 40 }
            GlassPane { x: 960; y: 20; width: 0; height: 60 }
        }
        Timer {
            interval: 1500
            running: true
            onTriggered: page.grabToImage(r => { r.saveToFile(Quickshell.env("GALLERY_OUT")); Qt.quit() },
                                          Qt.size(page.width * page.ratio, page.height * page.ratio))
        }
    }
}
