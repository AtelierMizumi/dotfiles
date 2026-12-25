import QtQuick
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// NextDNS, WARP, Tailscale, or all off.
SidePage {
    id: root

    title: OneLook.t("DNS / VPN", "DNS / VPN")
    keys: [{ icon: "refresh", name: OneLook.t("Refresh", "Làm mới"), run: () => VpnService.refresh() }]
    Component.onCompleted: VpnService.near = true
    Component.onDestruction: VpnService.near = false

    readonly property var choices: [
        { id: "nextdns", icon: "dns", title: "NextDNS", detail: OneLook.t("Encrypted DNS", "DNS mã hoá"), show: VpnService.has("nextdns") },
        { id: "warp", icon: "shield", title: "Cloudflare WARP", detail: VpnService.warpWaitsForTerms ? OneLook.t("Accept terms in terminal", "Cần chấp nhận điều khoản") : OneLook.t("Tunnel & DNS", "Đường hầm & DNS"), show: VpnService.has("warp") },
        { id: "tailscale", icon: "hub", title: "Tailscale", detail: VpnService.tailscaleName !== "" ? VpnService.tailscaleName : OneLook.t("Private mesh", "Mạng riêng"), show: VpnService.has("tailscale") },
        { id: "", icon: "public_off", title: OneLook.t("Off", "Tắt hết"), detail: OneLook.t("Network's own DNS", "Dùng DNS mặc định"), show: true }
    ].filter(c => c.show)

    Repeater {
        model: root.choices
        GlassRow {
            required property var modelData
            objectName: "vpn:" + (modelData.id || "off")
            width: 316
            kind: "choice"
            icon: modelData.icon
            title: modelData.title
            detail: VpnService.error !== "" && on ? VpnService.error : modelData.detail
            on: VpnService.active === modelData.id
            onTapped: VpnService.use(modelData.id)
        }
    }
}
