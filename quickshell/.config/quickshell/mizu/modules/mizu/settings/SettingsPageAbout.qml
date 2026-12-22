import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// About: what this shell is and who made the parts it is built from.
SettingsPage {
    id: page

    SectionCard {
        title: "This shell"

        // Clean ColorOS mark circle
        Item {
            width: 72
            height: 72

            Rectangle {
                anchors.fill: parent
                radius: 36
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0.0; color: SettingsLook.accent }
                    GradientStop { position: 1.0; color: SettingsLook.accentLight }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    size: 36
                    name: "water_drop"
                    fill: 1
                    color: SettingsLook.white
                }
            }
        }

        Column {
            width: page.fullWidth - 88
            spacing: 4

            Text {
                text: "mizu"
                color: SettingsLook.ink(page.dark)
                font.family: SettingsLook.font
                font.pixelSize: 28
                font.weight: Font.Bold
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "A Quickshell shell for niri. Its colours come from the wallpaper."
                color: SettingsLook.inkSub(page.dark)
                font.family: SettingsLook.font
                font.pixelSize: 14
            }

            Row {
                spacing: 10
                topPadding: 8

                SettingChip {
                    label: SettingsService.changedCount === 0 ? "Default settings"
                        : SettingsService.changedCount + (SettingsService.changedCount === 1 ? " setting changed" : " settings changed")
                    icon: "tune"
                }

                SettingChip {
                    label: "GPL-3.0"
                    icon: "balance"
                }
            }
        }
    }

    SectionCard {
        title: "Credits"

        Repeater {
            model: [
                { who: "Upstream shell · Blapples", what: "Built on upstream shell (GPL-3.0) by Blapples (see UPSTREAM.md)" },
                { who: "end4 · dots-hyprland", what: "The foundation of the upstream shell, and of how these pages are organised (GPL-3.0)" },
                { who: "Quickshell & niri", what: "The toolkit and the compositor this runs on" },
                { who: "noctalia", what: "The colour generator behind the wallpaper palette" },
                { who: "Material Symbols & Google Sans Flex", what: "Every icon and every letter" },
                { who: "emojibase", what: "The emoji data in the launcher (MIT)" },
                { who: "Open-Meteo & lyric providers", what: "Weather, and lyrics from LRCLIB, LyricsPlus, NetEase, QQ Music and Kugou" }
            ]

            delegate: Column {
                required property var modelData
                width: page.fullWidth
                spacing: 1

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: modelData.who
                    color: SettingsLook.ink(page.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }

                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: modelData.what
                    color: SettingsLook.inkSub(page.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 12
                }
            }
        }
    }
}
