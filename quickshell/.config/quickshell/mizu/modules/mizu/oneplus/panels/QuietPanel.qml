import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Do Not Disturb with timed options.
SidePage {
    id: root

    title: OneLook.t("Quiet", "Yên tĩnh")

    GlassRow {
        objectName: "quiet:now"
        width: 316
        kind: "toggle"
        icon: "notifications_off"
        title: OneLook.t("Do Not Disturb", "Không làm phiền")
        detail: QuietTimer.clock !== "" ? OneLook.t("Until ", "Đến ") + QuietTimer.clock : (QuietTimer.quiet ? OneLook.t("Notifications silenced", "Đang tắt thông báo") : OneLook.t("Notifications allowed", "Đang bật thông báo"))
        on: QuietTimer.quiet
        onTapped: QuietTimer.quiet ? QuietTimer.cancel() : root.source.toggleNotifications()
    }
    GlassRow {
        objectName: "quiet:hour"
        width: 316
        kind: "action"
        icon: "schedule"
        title: OneLook.t("For 1 hour", "Trong 1 giờ")
        detail: OneLook.t("Until ", "Đến ") + QuietTimer.when("hour")
        onTapped: QuietTimer.start("hour")
    }
    GlassRow {
        objectName: "quiet:morning"
        width: 316
        kind: "action"
        icon: "bedtime"
        title: OneLook.t("Until morning", "Đến sáng mai")
        detail: OneLook.t("Until ", "Đến ") + QuietTimer.when("morning")
        onTapped: QuietTimer.start("morning")
    }
    GlassRow {
        visible: QuietTimer.until > 0
        objectName: "quiet:cancel"
        width: 316
        kind: "action"
        icon: "notifications_active"
        title: OneLook.t("End timer now", "Huỷ hẹn giờ")
        onTapped: QuietTimer.cancel()
    }
}
