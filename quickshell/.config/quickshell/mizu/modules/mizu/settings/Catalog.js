// Everything Settings shows, as data: SettingsView.qml draws it, tests/js/settings-catalog checks that every option of
// SettingsService.qml is here once or has a reason not to be.
//
// A row: { kind, k | l, t: [english, vietnamese], d: a second line, icon, ... }
//   k     the option's key                    l     a name in SettingsLinks.qml, for what other services keep
//   kind  switch | choice (o: [[id, en, vi]], wide: under the title) | range (r: [from, to, step, unit], zero: words for 0)
//         text | action (confirm: asks for a second press) | block (a file of its own, `name`.qml)

const sw = (k, icon, t, d) => ({ kind: "switch", k, icon, t, d })
const swl = (l, icon, t, d) => ({ kind: "switch", l, icon, t, d })
const act = (l, icon, t, d, more) => Object.assign({ kind: "action", l, icon, t, d }, more)
const block = (name, t) => ({ kind: "block", name, t })

const PAGES = [
    { id: "connections", group: 0, icon: "wifi", t: ["Connections", "Kết nối"], wide: true, sections: [
        { rows: [Object.assign(block("BlockPanels", ["Wi-Fi, Bluetooth, VPN and DNS", "Wi-Fi, Bluetooth, VPN và DNS"]), { panels: ["wifi", "bluetooth", "vpn"] })] }
    ] },
    { id: "sound", group: 0, icon: "volume_up", t: ["Sound", "Âm thanh"], wide: true, sections: [
        { rows: [Object.assign(block("BlockPanels", ["Volume, outputs, EQ and microphone", "Âm lượng, đầu ra, EQ và micro"]), { panels: ["sound", "mic"] })] }
    ] },
    { id: "display", group: 0, icon: "light_mode", t: ["Display", "Màn hình"], sections: [
        { t: ["Brightness", "Độ sáng"], rows: [
            block("BlockBrightness", ["Brightness of each display", "Độ sáng từng màn hình"]),
            swl("nightLight", "nightlight", ["Night light", "Ánh sáng ấm"], ["Warmer colours for the evening", "Màu ấm hơn cho buổi tối"]),
            act("redetect", "refresh", ["Look for displays again", "Dò lại màn hình"])
        ] },
        { t: ["Size", "Kích thước"], rows: [
            { kind: "range", l: "shellScale", icon: "aspect_ratio", t: ["Size of the shell", "Cỡ giao diện"], d: ["On this display only", "Chỉ trên màn hình này"], r: [0.5, 3, 0.05, "×"] }
        ] },
        { t: ["Outputs and workspaces", "Đầu ra và không gian làm việc"], rows: [
            block("BlockScreens", ["Displays and their workspaces", "Các màn hình và không gian làm việc"]),
            act("niriConfig", "description", ["Open niri's config file", "Mở file cấu hình niri"], ["~/.config/niri/config.kdl", "~/.config/niri/config.kdl"])
        ] }
    ] },

    { id: "wallpaper", group: 1, icon: "image", t: ["Wallpaper and colour", "Hình nền và màu"], sections: [
        { t: ["Wallpaper", "Hình nền"], rows: [
            block("BlockWallpapers", ["Choose a wallpaper", "Chọn hình nền"]),
            act("wallpaperRandom", "shuffle", ["Any other picture", "Đổi ngẫu nhiên"]),
            sw("wallpaper.enabled", "wallpaper", ["Show the wallpaper", "Hiện hình nền"]),
            { kind: "range", k: "wallpaper.randomMinutes", icon: "autorenew", t: ["Change by itself", "Tự đổi"], r: [0, 240, 5, " min", " phút"], zero: ["Never", "Không"] },
            { kind: "range", k: "wallpaper.duration", icon: "timelapse", t: ["Crossfade", "Thời gian chuyển ảnh"], r: [100, 3000, 50, " ms"] },
            { kind: "text", l: "wallpaperFolder", icon: "folder", t: ["Folder", "Thư mục"], d: ["Empty: ~/Pictures/Wallpapers", "Để trống: ~/Pictures/Wallpapers"], hint: ["~/Pictures/Wallpapers", "~/Pictures/Wallpapers"] },
            act("wallpaperRescan", "refresh", ["Read the folder again", "Quét lại thư mục"])
        ] },
        { t: ["Colour", "Màu"], rows: [
            { kind: "choice", k: "theme.mode", icon: "contrast", t: ["Light or dark", "Sáng hay tối"], o: [["auto", "By wallpaper", "Theo hình nền"], ["light", "Light", "Sáng"], ["dark", "Dark", "Tối"]] },
            block("BlockPalette", ["Scheme and accent of this wallpaper", "Bảng màu và màu nhấn của hình nền này"])
        ] }
    ] },
    { id: "widgets", group: 1, icon: "widgets", t: ["Widgets", "Widget"], sections: [
        { t: ["Useful", "Hữu ích"], bare: true, rows: [Object.assign(block("BlockWidgets", ["Clock, weather, calendar, today, lyrics, profile, notes", "Đồng hồ, thời tiết, lịch, hôm nay, lời hát, hồ sơ, ghi chú"]), { set: "useful" })] },
        { t: ["Decorative", "Trang trí"], bare: true, rows: [Object.assign(block("BlockWidgets", ["Record, sky, picture frame", "Đĩa nhạc, bầu trời, khung ảnh"]), { set: "decor" })] },
        { t: ["Place", "Vị trí"], rows: [
            swl("arrange", "drag_pan", ["Arrange on the desktop", "Sắp xếp trên màn hình"], ["While this is on, widgets can be dragged", "Khi bật, bạn kéo thả widget ngay trên hình nền"]),
            { kind: "choice", l: "widgetMonitor", icon: "desktop_windows", t: ["Display for new widgets", "Màn hình cho widget mới"], wide: true }
        ] },
        { t: ["Options", "Tuỳ chọn"], rows: [
            { kind: "choice", l: "calendarSize", icon: "calendar_month", t: ["Calendar", "Lịch"], o: [["2x2", "Month", "Chỉ tháng"], ["full", "With entries", "Kèm sự kiện"]] },
            { kind: "choice", l: "todoSize", icon: "task_alt", t: ["Today", "Hôm nay"], o: [["2x2", "Next three", "Ba việc tới"], ["full", "Everything", "Tất cả"]] },
            { kind: "text", k: "widgets.photoFolder", icon: "photo_library", t: ["Folder of the picture frame", "Thư mục của khung ảnh"], d: ["Empty: the wallpapers", "Để trống: dùng thư mục hình nền"], hint: ["/home/…/Pictures", "/home/…/Pictures"] },
            { kind: "choice", l: "lyricsSource", icon: "lyrics", t: ["Lyrics from", "Nguồn lời hát"], wide: true },
            swl("lyricsWords", "text_fields", ["Light each word as it is sung", "Sáng từng chữ theo lời hát"]),
            swl("lyricsQuiet", "comments_disabled", ["Say nothing when a song has no lyrics", "Ẩn thông báo khi bài không có lời"])
        ] }
    ] },
    { id: "bar", group: 1, icon: "toast", t: ["Bar", "Thanh trên"], sections: [
        { t: ["Bar", "Thanh"], rows: [
            sw("bar.visible", "visibility", ["Show the bar", "Hiện thanh"]),
            { kind: "choice", l: "barPosition", icon: "vertical_align_top", t: ["Place", "Vị trí"], o: [["top", "Top", "Trên"], ["bottom", "Bottom", "Dưới"]] },
            swl("barHide", "expand_less", ["Hide until the pointer comes", "Tự ẩn tới khi chuột chạm mép"]),
            sw("bar.perMonitor", "desktop_windows", ["A layout for each display", "Mỗi màn hình một cách xếp"])
        ] },
        { t: ["What it shows", "Hiện những gì"], rows: [
            sw("bar.workspaces", "grid_view", ["Workspaces", "Không gian làm việc"]),
            { kind: "range", k: "bar.workspaceCount", icon: "tag", t: ["How many of them", "Số chấm không gian"], r: [1, 10, 1, ""] },
            sw("bar.activeWindow", "web_asset", ["The window in use", "Cửa sổ đang dùng"]),
            sw("bar.media", "music_note", ["Music", "Nhạc đang phát"]),
            sw("bar.clock", "schedule", ["Time", "Giờ"]),
            sw("bar.date", "calendar_month", ["Date", "Ngày"]),
            sw("bar.weather", "partly_cloudy_day", ["Weather", "Thời tiết"]),
            sw("bar.resources", "memory", ["Processor and memory", "CPU và RAM"]),
            sw("bar.status", "wifi", ["Wi-Fi, Bluetooth and sound", "Wi-Fi, Bluetooth và âm thanh"]),
            sw("bar.battery", "battery_full", ["Battery", "Pin"]),
            sw("bar.keyboardLayout", "keyboard", ["Keyboard language", "Ngôn ngữ bàn phím"]),
            sw("bar.notifications", "notifications", ["Notifications", "Chuông thông báo"]),
            sw("bar.tray", "apps", ["Apps in the background", "Ứng dụng chạy nền"]),
            sw("bar.privacy", "mic", ["Microphone or screen in use", "Báo khi micro hoặc màn hình đang được dùng"])
        ] }
    ] },
    { id: "motion", group: 1, icon: "animation", t: ["Motion", "Chuyển động"], sections: [
        { rows: [
            { kind: "choice", k: "motion.bounce", icon: "touch_app", t: ["Bounce", "Độ nhún"], d: ["Buttons, sliders, lists and dragged widgets", "Nút, thanh trượt, danh sách và widget khi kéo"], o: [["calm", "Calm", "Nhẹ"], ["medium", "Medium", "Vừa"], ["strong", "Strong", "Mạnh"]] },
            block("BlockMotion", ["Try the bounce", "Thử độ nhún"]),
            sw("motion.reduced", "motion_photos_off", ["Reduced motion", "Giảm chuyển động"], ["Panels appear in place, nothing bounces", "Bảng hiện ngay tại chỗ, không có gì nhún"])
        ] }
    ] },
    { id: "live2d", group: 1, icon: "person", t: ["Live2D", "Live2D"], sections: [
        { rows: [
            swl("l2dOn", "auto_awesome", ["Live2D wallpaper", "Hình nền Live2D"]),
            block("BlockModels", ["Choose a character", "Chọn nhân vật"])
        ] },
        { t: ["On the desktop", "Trên màn hình nền"], rows: [
            swl("l2dTips", "touch_app", ["Show touch points", "Hiện điểm chạm"]),
            swl("l2dLock", "lock", ["Lock the place", "Khoá vị trí"], ["Locked, a drag touches the character instead of moving it", "Khi khoá, kéo là chạm vào nhân vật chứ không dời chỗ"]),
            swl("l2dGaze", "visibility", ["Follow the pointer", "Nhìn theo chuột"]),
            { kind: "choice", l: "l2dScreens", icon: "desktop_windows", t: ["Display", "Màn hình"], wide: true },
            { kind: "choice", l: "l2dLayout", icon: "content_copy", t: ["Several displays", "Khi có nhiều màn hình"], d: ["A copy saves memory, but only the first can be touched", "Bản sao đỡ tốn bộ nhớ, nhưng chỉ màn hình đầu chạm được"], o: [["independent", "One each", "Mỗi màn một bản"], ["mirror", "A copy", "Bản sao"]] },
            swl("l2dFps", "speed", ["60 frames a second", "60 khung hình mỗi giây"], ["Off: 30, easier on the battery", "Tắt: 30, đỡ tốn pin"]),
            swl("l2dPause", "pause_circle", ["Pause under a fullscreen window", "Dừng khi có cửa sổ toàn màn hình"])
        ] },
        { t: ["Colour and storage", "Màu và bộ nhớ"], rows: [
            swl("l2dTheme", "palette", ["The shell takes the character's colours", "Giao diện lấy màu theo nhân vật"]),
            act("l2dPalette", "brush", ["Read the colours again", "Lấy lại màu ngay"]),
            act("l2dClean", "cleaning_services", ["Tidy up the downloads", "Dọn nhân vật đã tải"], ["The oldest go first; the one in use and pinned ones stay", "Bỏ nhân vật cũ nhất trước; giữ nhân vật đang dùng và đã ghim"], { confirm: true })
        ] }
    ] },

    { id: "phone", group: 2, icon: "smartphone", t: ["OnePlus 13", "OnePlus 13"], sections: [
        { t: ["The phone", "Điện thoại"], rows: [
            { kind: "choice", l: "phoneModel", icon: "smartphone", t: ["Model", "Mẫu máy"], wide: true },
            { kind: "choice", l: "phoneFinish", icon: "palette", t: ["Finish", "Màu máy"], wide: true },
            { kind: "choice", k: "files.chooser", icon: "folder_open", t: ["Window for choosing pictures", "Cửa sổ chọn ảnh đại diện"], wide: true, o: [["auto", "Automatic", "Tự động"], ["kdialog", "KDE", "KDE"], ["zenity", "GNOME", "GNOME"], ["yad", "yad", "yad"]] },
            act("phoneCast", "cast", ["Your real phone", "Điện thoại thật"], ["Show it on this one and use it from here", "Chiếu lên máy này và điều khiển từ đây"])
        ] },
        { t: ["Control centre", "Trung tâm điều khiển"], rows: [Object.assign(block("BlockTiles", ["Control centre tiles", "Ô trong trung tâm điều khiển"]), { keeps: ["control.tiles"] })] },
        { t: ["Opening it", "Mở điện thoại"], rows: [
            { kind: "choice", k: "phone.openMotion", icon: "bolt", t: ["Opening style", "Kiểu mở"], o: [["spin", "3D spin", "Xoay 3D"], ["snappy", "Snappy", "Nhanh"], ["instant", "Instant", "Tức thì"]] },
            sw("panel.hotEdge", "swipe_up", ["Rest the pointer at the bottom centre", "Để chuột ở giữa mép dưới"]),
            { kind: "range", k: "panel.hotDwell", icon: "timer", t: ["For how long", "Chờ bao lâu"], r: [40, 800, 20, " ms"] }
        ] },
        { t: ["Search", "Tìm kiếm"], rows: [
            sw("panel.typeToSearch", "keyboard", ["Typing starts a search", "Gõ chữ là tìm ngay"]),
            sw("launcher.clipboard", "content_paste", ["Remember what is copied", "Nhớ những gì đã sao chép"]),
            sw("launcher.webSuggestions", "travel_explore", ["Suggestions from the web", "Gợi ý từ web"], ["What you type is sent to DuckDuckGo", "Chữ bạn gõ được gửi tới DuckDuckGo"])
        ] }
    ] },
    { id: "lock", group: 2, icon: "lock", t: ["Lock and login", "Khoá và đăng nhập"], sections: [
        { t: ["Lock", "Khoá màn hình"], rows: [
            act("lockNow", "lock", ["Lock now", "Khoá ngay"]),
            { kind: "range", k: "idle.lockMinutes", icon: "timer", t: ["Lock when idle", "Tự khoá khi không dùng"], r: [0, 120, 5, " min", " phút"], zero: ["Never", "Không"] },
            { kind: "range", k: "idle.screenOffMinutes", icon: "tv_off", t: ["Screens off when idle", "Tắt màn hình khi không dùng"], d: ["This locks too", "Lúc tắt cũng khoá luôn"], r: [0, 120, 5, " min", " phút"], zero: ["Never", "Không"] },
            sw("lock.screenOffOnLock", "bedtime", ["Screens off when locking", "Tắt màn hình ngay khi khoá"]),
            sw("lock.sleepDesktop", "memory", ["Widgets rest while locked", "Cho widget nghỉ khi khoá"]),
            sw("lock.fingerprint", "fingerprint", ["Unlock with a fingerprint", "Mở khoá bằng vân tay"], ["Needs fprintd and an enrolled finger", "Cần fprintd và vân tay đã đăng ký"])
        ] },
        { t: ["Login", "Đăng nhập"], rows: [
            act("loginTheme", "login", ["Login screen", "Màn hình đăng nhập"])
        ] }
    ] },
    { id: "system", group: 2, icon: "tune", t: ["System", "Hệ thống"], sections: [
        { t: ["Language and time", "Ngôn ngữ và giờ"], rows: [
            { kind: "choice", l: "language", icon: "translate", t: ["Language", "Ngôn ngữ"], o: [["vi", "Tiếng Việt", "Tiếng Việt"], ["en", "English", "English"]] },
            swl("use24h", "schedule", ["24-hour time", "Giờ 24"])
        ] },
        { t: ["Weather", "Thời tiết"], rows: [
            { kind: "text", k: "weather.location", icon: "location_on", t: ["Place", "Địa điểm"], d: ["A city, or latitude, longitude", "Tên thành phố, hoặc vĩ độ, kinh độ"], hint: ["Da Nang", "Đà Nẵng"] },
            { kind: "choice", l: "degrees", icon: "thermostat", t: ["Degrees", "Đơn vị"], o: [["c", "°C", "°C"], ["f", "°F", "°F"]] }
        ] },
        { t: ["Notifications", "Thông báo"], rows: [
            swl("notifications", "notifications", ["Notifications", "Thông báo"]),
            { kind: "choice", k: "notify.style", icon: "toast", t: ["Where they appear", "Hiện ở đâu"], o: [["bar", "In the bar", "Trong thanh"], ["popup", "In a corner", "Ở góc"]] },
            sw("notify.quietFullscreen", "do_not_disturb_on", ["Quiet in fullscreen", "Im lặng khi toàn màn hình"], ["They wait in the list; urgent ones still show", "Vẫn nằm trong danh sách; tin khẩn vẫn hiện"]),
            sw("battery.alerts", "battery_alert", ["Low battery warnings", "Báo pin yếu"]),
            act("clearNotes", "clear_all", ["Clear the list", "Xoá danh sách thông báo"])
        ] },
        { t: ["Now", "Lúc này"], rows: [
            swl("keepAwake", "coffee", ["Keep awake", "Giữ màn hình sáng"]),
            swl("gameMode", "sports_esports", ["Game mode", "Chế độ chơi game"])
        ] },
        { t: ["This shell", "Giao diện này"], rows: [
            act("reload", "refresh", ["Reload the shell", "Tải lại giao diện"]),
            act("reset", "restart_alt", ["Reset all settings", "Đặt lại mọi cài đặt"], null, { confirm: true, danger: true }),
            block("BlockAbout", ["About and credits", "Giới thiệu và ghi công"])
        ] }
    ] }
]

// Options without a row, and why.
const ELSEWHERE = {
    "settings.page": "the page that was open last",
    "control.pinned": "read once, then turned into tiles",
    "calendar.marks": "set by a click on a day",
    "pictures.framing": "set in the picture framer",
    "phone.wallpaper": "the phone always shows the desktop's wallpaper now",
    "launcher.lcdWallpaper": "the old form of phone.wallpaper",
    "bar.compactWindow": "a workaround for one compositor bug, not a preference",
    "panel.idleUnloadSec": "memory housekeeping",
    "time.dateFormat": "only the old bar styles read it",
    "bar.scrollHints": "only the old bar styles read it",
    "tray.scroll": "only the old bar styles read it",
    "media.leftClick": "only the old bar styles read it",
    "weather.view": "only the old weather popup reads it",
    "lock.blur": "only the old lockscreens read it",
    "lock.crop": "only the old lockscreens read it",
    "lock.tone": "only the old lockscreens read it",
    "lock.powerButtons": "only the old lockscreens read it",
    "display.syncBrightness": "nothing reads it"
}

// Names the key binds, scripts and saved settings used before.
const OLD_NAMES = { quick: "display", appearance: "wallpaper", desktop: "widgets", general: "system", niri: "display", about: "system", l2d: "live2d" }

function at(id) {
    const i = PAGES.findIndex(p => p.id === (OLD_NAMES[id] || id))
    return i
}

function plain(text) {
    return String(text).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/đ/g, "d")
}

// Rows whose words, in either language and with or without marks, hold every word asked for. Titles before second lines.
function find(query) {
    const asked = plain(query).split(/\s+/).filter(w => w !== "")
    if (asked.length === 0)
        return []
    const first = [], second = []
    PAGES.forEach((page, p) => page.sections.forEach((section, s) => section.rows.forEach((row, r) => {
        const title = plain(row.t.join(" ")), all = title + " " + plain((row.d || []).concat(section.t || [], page.t).join(" "))
        const hit = { page: p, section: s, row: r, it: row, where: page.t }
        if (asked.every(w => title.includes(w)))
            first.push(hit)
        else if (asked.every(w => all.includes(w)))
            second.push(hit)
    })))
    return first.concat(second)
}

if (typeof module !== "undefined") module.exports = { PAGES, ELSEWHERE, OLD_NAMES, at, find, plain }
