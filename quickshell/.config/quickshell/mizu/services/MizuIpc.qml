import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root

    required property var phone
    required property var source      // QuickSource

    IpcHandler {
        target: "mizu"

        // Live wallpaper host (mizu-l2d): comma-separated screen names it draws on; "" hands them back.
        function liveWallpaper(screens: string): void {
            WallpaperService.liveScreens = screens === "" ? [] : screens.split(",").map(s => s.trim())
        }

        function l2dEnable(on: bool): void {
            L2dService.setEnabled(on)
        }

        function l2dToggle(): void {
            L2dService.toggle()
        }

        function l2dModel(prefab: string): void {
            L2dService.setModel(prefab)
        }

        function l2dTips(on: bool): void {
            L2dService.setTips(on)
        }

        function l2dReset(): void {
            L2dService.resetCamera()
        }

        function l2dLock(locked: bool): void {
            L2dService.setPlacementLocked(locked)
        }

        function l2dToggleLock(): void {
            L2dService.togglePlacementLocked()
        }

        function l2dLayout(mode: string): void {
            L2dService.setLayout(mode)
        }

        function l2dPalette(): void {
            L2dService.applyPalette(true)
        }

        function l2dCacheStatus(): string {
            L2dService.refreshLedger()
            return L2dService.cacheStatusText()
        }

        function l2dCacheEvict(prefab: string): void {
            L2dService.cacheEvict(prefab)
        }

        function l2dCacheClean(): void {
            L2dService.cacheClean()
        }

        function launcher(): void { root.phone.toggleOn(Compositor.focusedScreen(), "drawer") }
        function display(): void { root.phone.toggleOn(Compositor.focusedScreen(), "cast") }
        function quick(): void { root.phone.toggleOn(Compositor.focusedScreen(), "control") }
        function settings(): void { root.phone.open && root.phone.place === "settings" ? root.phone.close() : root.phone.openSettings(Compositor.focusedScreen(), "") }
        function clipboard(): void { root.phone.openMode("clip", true) }

        function dnd(): void {
            root.source.toggleNotifications()
        }

        function lock(): void {
            LockState.lock()
        }

        function volumeUp(): void {
            OSDSource.volumeUp()
        }

        function volumeDown(): void {
            OSDSource.volumeDown()
        }

        function volumeMute(): void {
            OSDSource.toggleMute()
        }

        function micMute(): void {
            OSDSource.toggleMicMute()
        }

        function brightnessUp(): void {
            OSDSource.brightnessUp()
        }

        function brightnessDown(): void {
            OSDSource.brightnessDown()
        }

        function mediaPlay(): void {
            MediaSource.togglePlaying()
        }

        function mediaNext(): void {
            MediaSource.next()
        }

        function mediaPrev(): void {
            MediaSource.previous()
        }

        function wallpaperNext(): void {
            WallpaperService.next(1)
        }

        function wallpaper(path: string): void {
            WallpaperService.setWallpaper(path, "")
        }

        function palette(): void {
            WallpaperService.runPalette()
        }
    }
}
