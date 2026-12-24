import QtQuick
import qs.modules.common.glass

Column {
    id: root
    topPadding: 10; bottomPadding: 12
    spacing: 4
    GlassText { x: 48; text: "mizu"; size: 24; strong: true }
    GlassText { x: 48; width: root.width - 64; wrapMode: Text.Wrap; soft: true; text: Glass.t("A Quickshell shell for niri, GPL-3.0. Its colours come from the wallpaper.", "Giao diện Quickshell cho niri, giấy phép GPL-3.0. Màu lấy từ hình nền.") }
    Repeater {
        model: [
            ["Blapples", "Upstream shell this one grew from (GPL-3.0, see UPSTREAM.md)", "Bộ giao diện gốc mà bản này phát triển từ đó (GPL-3.0, xem UPSTREAM.md)"],
            ["end4, dots-hyprland", "The foundation of the upstream shell (GPL-3.0)", "Nền tảng của bộ giao diện gốc (GPL-3.0)"],
            ["Quickshell, niri", "The toolkit and the compositor", "Bộ công cụ và trình quản lý cửa sổ"],
            ["noctalia", "The colour generator", "Bộ tạo bảng màu"],
            ["Material Symbols, Adwaita Sans", "Icons and letters", "Biểu tượng và chữ"],
            ["emojibase", "Emoji data (MIT)", "Dữ liệu emoji (MIT)"],
            ["Open-Meteo", "Weather", "Thời tiết"],
            ["LRCLIB, LyricsPlus, NetEase, QQ Music, Kugou", "Lyrics", "Lời hát"]
        ]
        Row {
            required property var modelData
            x: 48
            spacing: 10
            GlassText { width: 330; text: modelData[0]; strong: true; size: Glass.textSmall }
            GlassText { width: root.width - 410; text: Glass.t(modelData[1], modelData[2]); soft: true; size: Glass.textSmall }
        }
    }
}
