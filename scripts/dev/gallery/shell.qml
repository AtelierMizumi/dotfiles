import QtQuick
import Quickshell
import qs.modules.common.glass
import "modules/common/glass/GrowMath.js" as GrowMath
import "modules/common/glass/SlotText.js" as SlotText

// The glass parts in their states, for scripts/dev/glass-gallery.sh. $GALLERY_PAGE: parts (a picture) or grow (a panel
// opened, sent to another button half way and closed; its rect is logged on every frame).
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
            readonly property string name: Quickshell.env("GALLERY_PAGE")

            function save() { page.grabToImage(r => { r.saveToFile(Quickshell.env("GALLERY_OUT")); Qt.quit() }) }

            Rectangle { anchors.fill: parent; color: "#10278c" }
            Image { anchors.fill: parent; source: Quickshell.env("GALLERY_WALL") ? "file://" + Quickshell.env("GALLERY_WALL") : ""; fillMode: Image.PreserveAspectCrop }

            Loader { anchors.fill: parent; sourceComponent: page.name === "grow" ? grow : parts }
        }

        Component {
            id: parts
            Item {
                GlassPane {
                    x: 20; y: 20; width: 520; height: 42; radius: 21
                    Row {
                        x: 16
                        height: parent.height
                        spacing: 12
                        Slot { anchors.verticalCenter: parent.verticalCenter; widest: "100%"; text: SlotText.percent(7); align: Text.AlignRight }
                        Slot { anchors.verticalCenter: parent.verticalCenter; widest: "100%"; text: SlotText.percent(100); align: Text.AlignRight }
                        Slot { anchors.verticalCenter: parent.verticalCenter; widest: "99,9"; text: SlotText.rate(12.2 * 1048576, true).value; align: Text.AlignRight }
                        Slot { anchors.verticalCenter: parent.verticalCenter; widest: "MB/s"; text: "MB/s"; soft: true; size: Glass.textSmall }
                        Repeater {
                            model: ["wifi", "bluetooth", "volume_up", "battery_full", "notifications"]
                            GlassIcon { required property string modelData; anchors.verticalCenter: parent.verticalCenter; name: modelData }
                        }
                    }
                }
                GlassPane {
                    x: 560; y: 20; width: 260; height: 42; radius: 21
                    Slot { x: 16; width: 228; anchors.verticalCenter: parent.verticalCenter; text: "Harugatomori, một tên bài hát rất dài"; fades: true }
                }
                GlassPane { x: 840; y: 20; width: 86; height: 86; radius: 43 }
                GlassPane { x: 950; y: 20; width: 9; height: 60; radius: 40 }
                GlassPane { x: 980; y: 20; width: 0; height: 60 }
                GlassPane { x: 20; y: 90; width: 392; height: 176; GlassText { x: 22; y: 20; text: "Ấn giữ để mở rộng"; size: Glass.textTitle; strong: true } }
                GlassPane { x: 440; y: 90; width: 356; height: 300; radius: Glass.radiusPanel; deep: true }
                GlassPane {
                    x: 440; y: 410; width: 356; height: 330; radius: Glass.radiusPanel; deep: true
                    Column {
                        x: 20; y: 20
                        spacing: 6
                        GlassSlider { icon: "volume_up"; value: 40; caption: "40%" }
                        GlassRow { icon: "headphones"; title: "Tanchjim Bunny"; detail: "Không EQ"; kind: "choice"; on: true }
                        GlassRow { icon: "graphic_eq"; title: "ATH-M40x"; detail: "Neutral"; kind: "choice" }
                        GlassRow { icon: "lock"; title: "Tắt tiếng khi khoá máy"; kind: "switch"; on: true }
                        GlassRow { icon: "close"; title: "Đóng 2 ứng dụng và dừng?"; danger: true }
                    }
                }
                Row {
                    x: 30; y: 290
                    GlassToggle { icon: "headphones"; label: "Tai nghe"; on: true; expandable: true }
                    GlassToggle { icon: "sports_esports"; label: "Chơi game"; expandable: true }
                    GlassToggle { icon: "dark_mode"; label: "Dịu mắt"; on: true; tone: Glass.amber; expandable: true }
                    GlassToggle { icon: "do_not_disturb_on"; label: "Yên lặng"; on: true; tone: Glass.red }
                }
                Row {
                    x: 40; y: 420
                    spacing: 12
                    GlassSlider { vertical: true; icon: "brightness_6"; tone: Glass.amber; value: 62 }
                    GlassSlider { vertical: true; icon: "volume_up"; value: 40 }
                    GlassSlider { vertical: true; icon: "volume_off"; value: 6 }
                }
                Timer { interval: 1200; running: true; onTriggered: page.save() }
            }
        }

        Component {
            id: grow
            Item {
                id: stage
                property real began: 0
                Rectangle { id: one; x: 900; y: 300; width: 78; height: 78; radius: 39; color: "white" }
                Rectangle { id: two; x: 1000; y: 600; width: 78; height: 78; radius: 39; color: "white" }
                Component { id: low; Item { implicitHeight: 220 } }
                Component { id: high; Item { implicitHeight: 330; GlassText { x: 20; y: 20; text: "Tai nghe" } } }
                GrowPanel {
                    id: panel
                    anchors.fill: parent
                    fromRight: true
                    onClosed: { console.log("GROW closed"); page.save() }
                }
                function place(tile, h) { return GrowMath.beside(panel.rectOf(tile), 356, h, { x: 0, y: 0, width: 1200, height: 760 }, 860) }
                FrameAnimation {
                    running: true
                    onTriggered: if (panel.shown) { const n = panel.now; console.log("GROW", Math.round(elapsedTime * 1000), n.x.toFixed(2), n.y.toFixed(2), n.width.toFixed(2), n.height.toFixed(2)) }
                }
                Timer { interval: 700; running: true; onTriggered: { console.log("GROW open"); panel.openFrom(one, low, h => stage.place(one, h)) } }
                Timer { interval: 850; running: true; onTriggered: { console.log("GROW move"); panel.openFrom(two, high, h => stage.place(two, h)) } }
                Timer { interval: 1700; running: true; onTriggered: { console.log("GROW rest"); panel.close() } }
            }
        }
    }
}
