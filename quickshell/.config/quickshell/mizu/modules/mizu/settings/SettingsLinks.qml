import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.glass
import qs.modules.mizu.oneplus
import "../../../services/AppLaunch.js" as Launch
import "../oneplus/panels/L2dWords.js" as L2dWords

// What Settings changes outside SettingsService, by the names Catalog.js uses:
//   { get(), set(value), options(), detail(), run(), hidden() }, each only where it means something.
// `keeps:` names the options a service saves itself (tests/js/settings-catalog reads it).
QtObject {
    id: root

    required property var phone                // OnePlusPhone.qml
    readonly property var source: phone ? phone.source : null
    readonly property string screenName: phone ? phone.screenName : ""

    function screens() { return Quickshell.screens.map(s => ({ id: s.name, label: s.name })) }
    function home(path) { return path.startsWith("~/") ? Quickshell.env("HOME") + path.slice(1) : path }

    property bool copied: false

    readonly property var table: ({
        nightLight: { get: () => root.source?.nightLightOn ?? false, set: () => root.source.toggleNightLight() },
        redetect: { run: () => BrightnessService.redetect(), detail: () => BrightnessService.detecting ? Glass.t("Looking…", "Đang dò…") : "" },
        shellScale: { get: () => ShellScale.effectiveFor(root.screenName), set: v => ShellScale.setScale(root.screenName, v), reset: () => ShellScale.resetScale(root.screenName), changed: () => ShellScale.effectiveFor(root.screenName) !== ShellScale.defaultScale },
        niriConfig: { run: () => {
            const argv = ["xdg-open", Quickshell.env("HOME") + "/.config/niri/config.kdl"]
            Quickshell.execDetached(Launch.niriSpawnArgv(argv, Quickshell.env("NIRI_SOCKET")) ?? argv)
        } },

        wallpaperRandom: { run: () => WallpaperService.random() },
        // keeps: wallpaper.folder
        wallpaperFolder: { get: () => WallpaperService.customFolder, set: v => {
            SettingsService.set("wallpaper.folder", root.home(v.trim()))
            WallpaperService.rescan()
        } },
        wallpaperRescan: { run: () => WallpaperService.rescan(), detail: () => WallpaperService.files.length + Glass.t(" pictures", " ảnh") },

        arrange: { get: () => !EditMode.widgetsLocked, set: () => EditMode.toggleWidgetsLocked() },
        widgetMonitor: { get: () => DesktopMonitors.defaultScreen, set: v => DesktopMonitors.setDefault(v), options: () => DesktopMonitors.choices.map(c => c.id === "" ? { id: "", label: Glass.t("Automatic", "Tự động") } : c) },
        calendarSize: { get: () => CalendarCardService.size, set: v => CalendarCardService.setSize(v) },
        todoSize: { get: () => TodoService.size, set: v => TodoService.setSize(v) },
        lyricsSource: { get: () => LyricsService.preferred, set: v => LyricsService.setPreferred(v), options: () => [{ id: "auto", label: Glass.t("The best one", "Tự chọn") }].concat(LyricsService.providers.map(p => ({ id: p.id, label: p.name }))) },
        lyricsWords: { get: () => LyricsService.wordsOn, set: v => LyricsService.setWords(v) },
        lyricsQuiet: { get: () => LyricsService.hideNotes, set: v => LyricsService.setHideNotes(v) },

        barPosition: { get: () => BarPositionService.position, set: v => BarPositionService.setPosition(v) },
        // keeps: bar.hideMode
        barHide: { get: () => SettingsService.get("bar.hideMode") === "auto", set: v => SettingsService.set("bar.hideMode", v ? "auto" : "off") },

        // keeps: wallpaper.live, wallpaper.liveModel
        l2dOn: { get: () => L2dService.state === "running" || L2dService.state === "starting", set: () => L2dService.toggle(), detail: () => L2dService.running ? L2dService.currentSkinInfo.shipName : L2dWords.say(L2dService.statusText, OneLook.vi) },
        // keeps: wallpaper.liveTips
        l2dTips: { get: () => L2dService.tips, set: () => L2dService.toggleTips() },
        // keeps: wallpaper.placementLocked
        l2dLock: { get: () => L2dService.placementLocked, set: () => L2dService.togglePlacementLocked() },
        // keeps: wallpaper.gazeFollow
        l2dGaze: { get: () => L2dService.gaze, set: () => L2dService.toggleGaze() },
        // keeps: wallpaper.liveOutputs
        l2dScreens: { get: () => L2dService.currentOutputs, set: v => L2dService.setOutputs(v), options: () => [{ id: "", label: Glass.t("All", "Tất cả") }].concat(root.screens()) },
        // keeps: wallpaper.liveLayout
        l2dLayout: { get: () => L2dService.currentLayout, set: v => L2dService.setLayout(v) },
        // keeps: wallpaper.liveFps
        l2dFps: { get: () => L2dService.currentFps === 60, set: () => L2dService.toggleFps() },
        // keeps: wallpaper.livePauseMode
        l2dPause: { get: () => L2dService.currentPauseMode !== "never", set: v => L2dService.setPauseMode(v ? "fullscreen" : "never") },
        // keeps: wallpaper.liveTheme
        l2dTheme: { get: () => L2dService.liveTheme, set: () => L2dService.toggleLiveTheme() },
        l2dPalette: { run: () => L2dService.applyPalette(true) },
        l2dClean: { run: () => L2dService.cacheClean() },

        // keeps: phone.model
        phoneModel: { get: () => OnePhones.chosen?.id ?? "", set: v => SettingsService.set("phone.model", v), options: () => OnePhones.list.map(p => ({ id: p.id, label: p.name })) },
        // keeps: phone.finish
        phoneFinish: { hidden: () => OnePhones.finishes.length === 0, get: () => (OnePhones.finishes.find(f => f.name === SettingsService.get("phone.finish")) ?? OnePhones.finishes[0])?.name ?? "", set: v => SettingsService.set("phone.finish", v), options: () => OnePhones.finishes.map(f => ({ id: f.name, label: f.name })) },
        phoneCast: { run: () => root.phone.go("cast") },

        lockNow: { run: () => root.phone.lock() },
        loginTheme: {
            detail: () => root.copied ? Glass.t("Command copied: paste it into a terminal", "Đã chép lệnh, dán vào terminal để cài")
                : Glass.t("Press to copy the command that installs it, or renews its wallpaper", "Bấm để chép lệnh cài, hoặc cập nhật hình nền của nó"),
            run: () => {
                Quickshell.clipboardText = "bash \"$(readlink -f '" + Quickshell.shellDir + "')/../../../../scripts/install-sddm-mizu.sh\""
                root.copied = true
            }
        },

        // keeps: system.language
        language: { get: () => SettingsService.get("system.language"), set: v => { SettingsService.set("system.language", v); L2dService.setLanguage(v) } },
        // keeps: time.use24h
        use24h: { get: () => SettingsService.flag("time.use24h"), set: v => { SettingsService.set("time.use24h", v); ClockService.setUse24h(v) } },
        // keeps: weather.fahrenheit
        degrees: { get: () => SettingsService.flag("weather.fahrenheit") ? "f" : "c", set: v => SettingsService.set("weather.fahrenheit", v === "f") },
        // keeps: notify.on
        notifications: { get: () => SettingsService.flag("notify.on"), set: () => root.source.toggleNotifications() },
        clearNotes: { detail: () => { const n = root.phone?.notificationSource?.count ?? 0; return n === 0 ? Glass.t("It is empty", "Đang trống") : n + Glass.t(" waiting", " tin đang chờ") }, run: () => root.phone.notificationSource.clearAll() },
        keepAwake: { get: () => root.source?.keepAwakeOn ?? false, set: () => root.source.toggleKeepAwake() },
        gameMode: { get: () => root.source?.gameModeOn ?? false, set: () => root.source.toggleGameMode() },
        reload: { run: () => Quickshell.reload(true) },
        reset: { detail: () => SettingsService.changedCount === 0 ? Glass.t("Nothing was changed", "Chưa đổi gì") : SettingsService.changedCount + Glass.t(" changed", " mục đã đổi"), run: () => SettingsService.reset() }
    })
}
