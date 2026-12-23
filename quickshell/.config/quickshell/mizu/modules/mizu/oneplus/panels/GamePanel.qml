import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Game Mode, power profile, and keep-awake.
SidePage {
    id: root

    title: OneLook.t("Game", "Chế độ game")

    GlassRow {
        objectName: "game:mode"
        width: 316
        kind: "switch"
        icon: "sports_esports"
        title: OneLook.t("Game Mode", "Chế độ game")
        detail: root.source.gameModeOn ? OneLook.t("Animations & blur reduced", "Giảm hiệu ứng & mờ") : OneLook.t("Normal desktop effects", "Hiệu ứng bình thường")
        on: root.source.gameModeOn
        onTapped: root.source.toggleGameMode()
    }
    GlassRow {
        objectName: "game:power"
        width: 316
        kind: "action"
        icon: "bolt"
        title: OneLook.t("Power profile", "Mức hiệu năng")
        detail: root.source.powerProfileName
        onTapped: root.source.cyclePowerProfile()
    }
    GlassRow {
        objectName: "game:awake"
        width: 316
        kind: "switch"
        icon: "coffee"
        title: OneLook.t("Keep awake", "Giữ màn sáng")
        detail: root.source.keepAwakeOn ? OneLook.t("Screen will not sleep", "Không tự tắt màn") : OneLook.t("Normal sleep timer", "Theo giờ ngủ thường")
        on: root.source.keepAwakeOn
        onTapped: root.source.toggleKeepAwake()
    }
}
