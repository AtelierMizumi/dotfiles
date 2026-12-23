import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Switch input method language (fcitx5).
SidePage {
    id: root

    title: OneLook.t("Typing", "Bộ gõ")
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => InputMethodService.refresh() }]

    readonly property var labels: ({ vi: OneLook.t("Vietnamese", "Tiếng Việt"), en: OneLook.t("English", "Tiếng Anh"), ja: OneLook.t("Japanese", "Tiếng Nhật") })

    SideList {
        rows: Math.max(2, Math.min(5, InputMethodService.methods.length))
        keys: InputMethodService.methods.join("\n")
        empty: OneLook.t("No input method found", "Không thấy bộ gõ nào")
        row: GlassRow {
            property string key: ""
            readonly property string lang: InputMethodService.language(key)
            objectName: "typing:" + key
            width: 316
            kind: "choice"
            icon: "keyboard"
            title: root.labels[lang] ?? key
            detail: InputMethodService.error !== "" && on ? InputMethodService.error : key
            on: InputMethodService.current === key
            onTapped: InputMethodService.use(key)
        }
    }
}
