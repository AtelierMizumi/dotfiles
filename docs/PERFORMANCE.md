# mizu shell: what it costs, and where to look

Measured on 2026-10-25 with `scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu` (the shell in the nested
niri, one 942x1010 output, Qt 6.12, quickshell 0.3.2, tokens from a bright wallpaper). Run it again after a change that
adds a window, a timer or a big image; numbers below are the baseline.

## Idle cost (2026-12-04 update)

Measured on 2026-12-04 with `scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu` (nested niri, `settle=25s`, `measure=15s`, Qt 6.12.1, quickshell 0.3.2):

| State / Configuration | RSS | CPU (idle) | Children | Notes |
|---|---:|---:|---:|---|
| Baseline (`f860256`, phones always built) | 428–480 MB | 1.27–1.40 % | 4 | `QuickPanel` + `LauncherPhone` resident at boot |
| Baseline without `bars` (`Variants`) | 474 MB | 0.73 % | 3 | |
| After refactor — cold boot idle | 355–428 MB | 1.00–1.20 % | 1 | Phones unloaded via `PhoneIdleGate`; `KeyboardLayoutSource` shares `NiriWorkspaces` socket |
| After refactor — warm loaded (`QuickPanel` + `Settings` + `LauncherPhone` opened) | 501 MB | — | 1 | +73 MB RSS over the same session's 428 MB cold boot |
| After refactor — post-unload (after `panel.idleUnloadSec` + `gc()`) | 477 MB | 1.20 % | 1 | 24 MB reclaimed to OS immediately; remaining pages held in glibc/Qt arenas |
| After refactor — without `bars` | 381 MB | 0.67 % | 1 | `Bar` adds ~0.3–0.5 % CPU (scene graph + D-Bus/clock/status listeners) |

Repeated on 2026-12-22 after the port onto `feat/mizu-l2d`, both shells measured side by side, twice (`settle=22s`,
`measure=20s`): cold-boot RSS was 453 and 415 MB against 499 and 480 MB before the split, with 1 child process instead
of 4. Idle CPU showed no clear difference: whichever nested window was visible spent about 1.4 % more on rendering. A cold open
of the Quick Panel took about 0.2 s to map its window, against 0.08 s when it was resident.

### Hybrid Idle-Unload & Modular Architecture (`2026-12-04`)

1. **`PhoneIdleGate` (`modules/mizu/phone/PhoneIdleGate.qml`)**:
   - Controlled by `panel.idleUnloadSec` in `services/SettingsService.qml` (default `300` seconds; `0` = keep resident once opened).
   - Both `QuickPanel.qml` (`QuickPanelStage.qml`) and `LauncherPhone.qml` (`LauncherPhoneStage.qml`) start unloaded at boot, wake immediately on demand via `LazyLoader` + FIFO pending-intent queue (`runOnStage`), stay warm for fast re-open during active use, and unload + trigger `gc()` after `panel.idleUnloadSec` seconds of idle.
2. **Modular `QuickPanel` Decomposition**:
   - `QuickPanel.qml` (controller, <= 600 LOC) + `QuickPanelStage.qml` (windows, animations, `PhoneBody`, `SettingsStage`, `PowerMenu`).
   - `QuickPanelFace.qml` (pure-UI facade) split into `QuickPanelFaceKey.qml`, `QuickPanelBanner.qml`, `QuickPanelHeader.qml`, `QuickPanelToggles.qml`, `QuickPanelEditTray.qml`, `QuickPanelNotifications.qml`, `QuickPanelDialogs.qml`, `QuickPanelHeadsUp.qml`.
   - Pure JS logic extracted with Node unit tests (`tests/test_mizu_js.sh`): `QuickPanelMath.js`, `NotificationGrouping.js`, `CanvasBrightness.js`, plus `PhoneRoute.js` tests.
3. **Bar Child-Process & Poller Reduction**:
   - `KeyboardLayoutSource.qml` now reads `Compositor.keyboardLayoutCode` (`NiriWorkspaces.qml` + `NiriMath.js`) instead of spawning a second `niri msg -j event-stream` child process per bar.
   - `scripts/system/status-icons.sh` skips `bluetoothctl devices Connected` when Bluetooth is powered off or absent.

## Historical baseline (2026-10-25)

Measured on 2026-10-25 with `scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu` (the shell in the nested
niri, one 942x1010 output, Qt 6.12, quickshell 0.3.2, tokens from a bright wallpaper):

| What runs | RSS | CPU (idle) |
|---|---|---|
| empty `ShellRoot {}` (the Qt + Mesa floor) | 314 MB | 0.00 % |
| + wallpaper layer | 403 MB | 0.00 % |
| everything except the desktop widgets | 633 MB | 0.47 % |
| ... without the bars | 595 MB | 0.07 % |
| ... without the two phones (Quick Panel, launcher) | 503 MB | 0.40 % |
| everything | ~700 MB | 0.6 - 0.8 % |

- About 340 MB of the RSS is shared library mappings (`SHR` in `top`); the private part is about 370 MB
  (`Pss_Anon` in `/proc/<pid>/smaps_rollup`).
- The CPU is the QML main thread (clock ticks, bindings); the render threads stay near 0.1 %, so nothing animates
  while idle. Every recurring timer in the tree has a `running:` condition (the Quick Panel's pollers only run while
  the panel is open; the resource and status pollers only while the bar shows them).
- Child processes at idle: `niri msg -j event-stream`, `dbus-monitor` (logind), two `wl-paste --watch cliphist store`.
  The Keep Awake inhibitor exists only while Keep Awake is on.

## Where the memory is

1. The two phones (`QuickPanel` and `LauncherPhone`): unloaded at boot and after `panel.idleUnloadSec` (default `300` s) of idle via `PhoneIdleGate` + `LazyLoader`. Cold first open builds the stage on demand (~0.5–1 s), while warm re-opens inside the idle window remain instant.
2. The bars: ~33–45 MB, with popups (weather, calendar, battery, resources, media) already lazily loaded on first open via `LazyLoader`.
3. Desktop widgets: ~65 MB with all five shown. They use staggered `LazyLoader`, unload in Game Mode, and sleep while the lockscreen is up.

Wallpaper images are decoded at the output's pixel size (`sourceSize`), never at the file's, and are not cached.

## Setup choices that matter

- `niri/.config/niri/scripts/shell-start` supervises the shell: an error exit (a crash, the OOM killer) restarts it
  after a second, a clean exit does not, and five quick failures in a row stop it so a broken config cannot spin the
  CPU. `scripts/switch-shell.sh` stops that supervisor before it stops the shell, otherwise a rollback to Noctalia
  would be undone by a restart.
- Packages come from the repos (`quickshell`, `ttf-material-symbols-variable`, `wlsunset`, `cliphist`,
  `brightnessctl`); nothing is installed from a local directory.
- Keep Awake is a `systemd-inhibit` started under `setpriv --pdeathsig TERM`, so quitting the shell releases it. Its
  saved state lives in `$XDG_RUNTIME_DIR/mizu` (tmpfs): a reload keeps it, a new login clears it.
- Idle policy (screen off at 1800 s, lock at 2700 s, never suspend) is the shell's `Idle.qml`; Keep Awake and
  fullscreen video block it through logind's idle inhibitor.
- niri itself is left at its defaults for rendering (no window shadows, no blur); the cheap wins there are already
  taken.

## How to measure something specific

- Whole shell: `scripts/dev/measure-idle.sh <shell dir>`. A smaller shell for an experiment is a directory whose
  `shell.qml` is yours and whose other entries are symlinks into the real tree (`modules`, `services`, `scripts`,
  `palette`, `assets`, `ReloadPopup.qml`).
- Unreferenced files: `python3 -I -B scripts/dev/orphans.py quickshell/.config/quickshell/mizu` (a test runs it).
- Names that resolve to nothing: `python3 -I -B scripts/dev/qml_unresolved.py quickshell/.config/quickshell/mizu`.
