// L2dService says how it is doing in English.
const KNOWN = [["Stopped", "Đang tắt"], ["Starting", "Đang bật"], ["Stopping", "Đang tắt dần"], ["Preparing", "Đang chuẩn bị"], ["Downloading", "Đang tải nhân vật"], ["Download failed", "Tải không được"], ["Failed to download", "Tải không được"], ["Failed to start", "Không bật được"]]

function say(text, vi) {
    const hit = vi ? KNOWN.find(k => text.startsWith(k[0])) : null
    return hit ? hit[1] : text
}
