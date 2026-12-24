// What the launcher's rows say in Vietnamese. The matching itself (Extras.js) stays on the English words.

const VI = {
    lock: ["Khoá màn hình", ""],
    sleep: ["Ngủ", "Giữ mọi thứ trong RAM"],
    hibernate: ["Ngủ đông", "Lưu xuống ổ đĩa rồi tắt"],
    reboot: ["Khởi động lại", ""],
    poweroff: ["Tắt máy", ""],
    logout: ["Đăng xuất", "Kết thúc phiên niri"],
    firmware: ["Khởi động vào BIOS", "Mở phần thiết lập UEFI"],
    panel: ["Điện thoại", "Mở hoặc đóng"],
    wallpaper: ["Đổi hình nền", "Sang ảnh kế tiếp"],
    shot: ["Chụp một vùng", "Lưu và sao chép luôn"],
    mutespk: ["Tắt / bật tiếng loa", ""],
    mutemic: ["Tắt / bật micro", ""],
    theme: ["Sáng / tối", "Đổi chế độ màu"],
    wifi: ["Tắt / bật Wi-Fi", ""],
    bluetooth: ["Tắt / bật Bluetooth", ""],
    clipwipe: ["Xoá lịch sử sao chép", "Không lấy lại được"],
}

function say(row, vi) {
    const own = { title: String(row.title || ""), sub: String(row.sub || "") }
    if (!vi)
        return own
    if (row.kind === "shell") {
        if (String(row.command || "") === "")
            return { title: row.terminal ? "Chạy trong terminal" : "Chạy lệnh", sub: "> chạy nền, $ mở terminal" }
        return { title: own.title, sub: row.terminal ? "Chạy trong terminal" : "Chạy nền, xong sẽ báo kết quả" }
    }
    const said = Object.prototype.hasOwnProperty.call(VI, row.id) ? VI[row.id] : null
    return said ? { title: said[0], sub: said[1] } : own
}

if (typeof module !== "undefined") module.exports = { VI, say }
