import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: root

    required property var phone
    required property var source      // QuickSource

    function doLauncher(): void { root.phone.toggleOn(Compositor.focusedScreen(), "drawer") }
    function doDisplay(): void { root.phone.toggleOn(Compositor.focusedScreen(), "cast") }
    function doQuick(): void { root.phone.toggleOn(Compositor.focusedScreen(), "control") }
    function doSettings(): void { root.phone.open && root.phone.place === "settings" ? root.phone.close() : root.phone.openSettings(Compositor.focusedScreen(), "") }
    function doClipboard(): void { root.phone.openMode("clip", true) }

    function dispatchFifo(raw: string): void {
        const line = raw.trim()
        if (line === "")
            return
        if (line.startsWith("wallpaper ")) {
            WallpaperService.setWallpaper(line.slice(10), "")
            return
        }
        switch (line) {
        case "launcher": root.doLauncher(); break
        case "display": root.doDisplay(); break
        case "quick": root.doQuick(); break
        case "settings": root.doSettings(); break
        case "clipboard": root.doClipboard(); break
        case "dnd": root.source.toggleNotifications(); break
        case "volumeUp": OSDSource.volumeUp(); break
        case "volumeDown": OSDSource.volumeDown(); break
        case "volumeMute": OSDSource.toggleMute(); break
        case "micMute": OSDSource.toggleMicMute(); break
        case "brightnessUp": OSDSource.brightnessUp(); break
        case "brightnessDown": OSDSource.brightnessDown(); break
        case "mediaPlay": MediaSource.togglePlaying(); break
        case "mediaNext": MediaSource.next(); break
        case "mediaPrev": MediaSource.previous(); break
        case "wallpaperNext": WallpaperService.next(1); break
        case "palette": WallpaperService.runPalette(); break
        }
    }

    // Kernel FIFO listener for sub-3ms keybind dispatch (shell-ipc writes here before falling back to `qs ipc`).
    // Uses a single blocking `cat` (0% CPU when idle). Metadata stores "<pid of this shell>\n<shellDir>\n" for safe routing.
    // The FIFO is made afresh: the reader of a shell that crashed may live on, and would swallow commands from the old one.
    // `lock` is not taken here: nobody would notice if it got lost.
    Process {
        id: fifoReader
        running: true
        command: [
            "sh", "-c",
            'dir="${XDG_RUNTIME_DIR:-/tmp}/mizu"; mkdir -p "$dir"; chmod 700 "$dir"; '
            + 'fifo="$dir/ipc.fifo"; meta="$dir/ipc.meta"; '
            + 'rm -f "$fifo"; mkfifo -m 600 "$fifo" || exit 1; '
            + 'exec 3<>"$fifo"; printf "%s\\n%s\\n" "$2" "$1" > "$meta.tmp" && mv -f "$meta.tmp" "$meta"; '
            + 'exec cat <&3',
            "sh", Quickshell.shellDir, String(Quickshell.processId)
        ]
        stdout: SplitParser {
            onRead: line => root.dispatchFifo(line)
        }
    }

    Component.onDestruction: {
        fifoReader.running = false
    }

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

        function launcher(): void { root.doLauncher() }
        function display(): void { root.doDisplay() }
        function quick(): void { root.doQuick() }
        function settings(): void { root.doSettings() }
        function clipboard(): void { root.doClipboard() }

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
