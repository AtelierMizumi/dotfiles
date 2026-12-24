import QtQuick
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.glass

// How the colours are taken from this wallpaper: a scheme and an accent, kept for this picture only
// (scripts/state/palette-override.sh; the palette is made again after each change).
Column {
    id: root
    readonly property string script: Directories.script("state/palette-override.sh")
    readonly property string wallpaper: WallpaperService.current
    property var entry: ({})
    readonly property string scheme: typeof entry.scheme === "string" ? entry.scheme : "auto"
    readonly property string accent: typeof entry.accent === "string" ? entry.accent : ""
    readonly property bool busy: writer.running

    function read() { if (root.wallpaper !== "") reader.exec(["sh", root.script, "get", root.wallpaper]) }
    function write(args) { if (root.wallpaper !== "" && !writer.running) writer.exec(["sh", root.script].concat(args)) }
    onWallpaperChanged: root.read()
    Component.onCompleted: root.read()
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.entry = JSON.parse(text) || {} } catch (e) { root.entry = {} }
            }
        }
    }
    Process { id: writer; onExited: code => { root.read(); if (code === 0) WallpaperService.runPalette() } }

    component Words: Item {
        property string icon: ""
        property string title: ""
        property string detail: ""
        width: root.width; height: 60
        GlassIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: parent.icon; size: 22 }
        Column {
            x: 48; anchors.verticalCenter: parent.verticalCenter
            GlassText { text: parent.parent.title; strong: true }
            GlassText { text: parent.parent.detail; size: Glass.textSmall; soft: true }
        }
    }

    Words { icon: "palette"; title: Glass.t("Scheme", "Bảng màu"); detail: Glass.t("For this wallpaper only", "Chỉ cho hình nền này") }
    SetOptions {
        x: 48; width: root.width - 64
        wraps: true
        enabled: !root.busy
        opacity: root.busy ? 0.5 : 1
        current: root.scheme
        options: [["auto", "Automatic", "Tự động"], ["faithful", "Faithful", "Sát ảnh"], ["soft", "Soft", "Dịu"], ["vibrant", "Vibrant", "Rực"], ["m3-content", "Material", "Material"], ["m3-tonal-spot", "Material, quiet", "Material dịu"], ["m3-monochrome", "Grey", "Xám"]].map(o => ({ id: o[0], label: Glass.t(o[1], o[2]) }))
        onPicked: id => root.write(["set", root.wallpaper, "scheme", id])
    }
    Words { icon: "colorize"; title: Glass.t("Accent", "Màu nhấn"); detail: root.accent === "" ? Glass.t("Chosen by the shell", "Giao diện tự chọn") : Glass.t("Your choice", "Bạn đã chọn") }
    Row {
        x: 48
        height: 58
        spacing: 12
        enabled: !root.busy
        opacity: root.busy ? 0.5 : 1
        SetOptions { options: [{ id: "", label: Glass.t("Automatic", "Tự động") }]; current: root.accent; onPicked: root.write(["set", root.wallpaper, "accent", "auto"]) }
        Repeater {
            model: Tokens.series
            Rectangle {
                id: dot
                required property string modelData
                readonly property bool on: root.accent !== "" && root.accent === modelData.toLowerCase()
                width: 42; height: 42; radius: 21
                color: modelData
                scale: press.down ? Glass.pressed : 1
                Behavior on scale { Bounce { down: press.down } }
                Rectangle { anchors.centerIn: parent; visible: dot.on; width: 24; height: 24; radius: 12; color: Glass.active; GlassIcon { anchors.centerIn: parent; name: "check"; color: Glass.blue } }
                FocusMark { shown: press.activeFocus; radius: 25 }
                PressArea { id: press; anchors.fill: parent; holds: false; cursorShape: Qt.PointingHandCursor; onTapped: root.write(["set", root.wallpaper, "accent", dot.modelData]); Accessible.role: Accessible.RadioButton; Accessible.name: dot.modelData; Accessible.checked: dot.on }
            }
        }
    }
}
