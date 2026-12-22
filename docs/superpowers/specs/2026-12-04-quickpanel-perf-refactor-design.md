# Mizu QuickPanel Refactor & Idle Performance Optimization — Design Spec

**Date**: 2026-12-04  
**Scope**: `quickshell/.config/quickshell/mizu/` (`QuickPanel`, `QuickPanelFace`, `LauncherPhone`, `Bar`, pure JS helpers)  
**Target Executor**: Gemini Neon (TDD step-by-step via implementation plan)

---

## 1. Goals & Constraints

1. **Modularity & Maintainability**: Split the two largest monolithic QML files—`QuickPanel.qml` (2,743 LOC) and `QuickPanelFace.qml` (2,744 LOC)—into small, single-responsibility QML modules and pure JS logic modules with unit tests.
2. **Idle RAM Reduction (Hybrid Idle-Unload)**: Keep `QuickPanel` and `LauncherPhone` fast/instant while actively used, and unload their heavy `PanelWindow` + `PhoneBody` + Face trees after a configurable idle timeout (`panel.idleUnloadSec`, default `300` seconds; `0` = keep resident). Cold-open latency of ~0.5–1s after long idle is explicitly accepted.
3. **Bar Idle CPU Audit & Reduction**: Re-measure the current shell baseline with `scripts/dev/measure-idle.sh` (since `docs/PERFORMANCE.md` dates from 2026-10-25 and `Bar.qml` popups already use `LazyLoader`), then optimize verified idle CPU hotspots in `Bar` / bar services.
4. **Zero Regressions**: Preserve all external QML contracts (`shell.qml`, `Bar.qml`, `MizuIpc.qml`, `NotificationSource.qml`, `SettingsStage.qml`, `PanelImages.qml`), all IPC endpoints, and keep `bash tests/run-all.sh`, `orphans.py`, and `qml_unresolved.py` passing at 0 errors.

### Non-Goals (Deferred to Later Phases)
- Refactoring other >1,000 LOC files (`WeatherCardWidget.qml`, `CalendarCardWidget.qml`, `QuickSource.qml`, `UserCardWidget.qml`, `LyricsService.qml`, `PhoneBody.qml`, `ClockWidget.qml`, `TodoWidget.qml`, `LockCalendar.qml`, `WeatherPopup.qml`, `LockSurface.qml`, `SettingsPageDesktop.qml`).
- Merging `LauncherPhone.qml` and `QuickPanel.qml` into a single phone window.
- Fixing repo hygiene items (`README.md`, `CHANGELOG.md`, `test_keep_awake_state.sh` warnings, stale worktrees) — track separately unless explicitly requested.

---

## 2. Existing Contracts & Test Coupling

Any refactor MUST respect or cleanly update these verified coupling points:

1. **External Consumers of `QuickPanel.qml`**:
   - `shell.qml`: passes `source`, `notificationSource`, `barWindows`, `picker` (unused/legacy check: keep property or clean unused `picker` only if safe — note `shell.qml:132` passes `picker: wallpaperEntry`), `appSource`, `launcher`; connects `onOpenChanged`, `onSettingsOpenChanged`.
   - `Bar.qml`: reads `hotEdge`, `hotWidth`, `hotHeight`, `notificationSource.count`, `source.notificationsOn`; calls `toggleOn(win.screen)`.
   - `MizuIpc.qml`: reads `settingsOpen`; calls `toggleOn`, `openSettings`, `close`.
   - `LauncherPhone.qml`: reads `open`, `settingsOpen`; calls `close()`.
   - `QuickPanel.qml` internal IPC targets: `quickpanel`, `launcherphone`, `settings`, `wallpapers`, `power`, `phone`.
2. **Existing Static & JS Tests**:
   - `tests/test_mizu_launcher_phone.py`: asserts `ENTRY_POINTS` (`openOn`, `openWithText`, `close`, `toggleOn`, `property bool open`, `required property var source`, `property var quickPanel`), `shell.qml` properties, and checks `id:` declarations vs `<id>.` usages in `LauncherPhone.qml`.
   - `tests/test_mizu_l2d.py`: asserts `case "l2d"`, `property bool l2dOn`, `signal l2dToggled()` in `QuickPanelFace.qml` and `onL2dToggled: root.source.toggleL2d()` in `QuickPanel.qml` (or requires test update if moved; keeping facade properties/wiring on `QuickPanelFace.qml` avoids unnecessary churn while moving implementation).
   - `tests/test_mizu_tokens_used.py`: checks `QuickPanelFace.qml` over-picture ink (`mt.onPicture` vs `textWhite`). Any extracted sub-component that renders over banner/wallpaper must follow the same rule (and can be added to `test_mizu_tokens_used.py` coverage).
   - `tests/js/ink-test/brightness_unit.js`: extracts `function brightness` from `QuickPanelFace.qml` (`modules/mizu/quickPanel/QuickPanelFace.qml`). When moving `brightness()` into `QuickPanelBanner.qml` or a shared `.js` helper, update `brightness_unit.js` accordingly in the same TDD step.
   - `scripts/dev/orphans.py` & `scripts/dev/qml_unresolved.py`: every new `.qml` and `.js` file must be referenced by type/filename and resolve cleanly.

---

## 3. Architectural Design

### Seam 1: Pure JS Logic Extraction & Unit Tests (First, Lowest Risk)

Extract pure deterministic logic out of QML into `.js` libraries (`.pragma library`) under `quickshell/.config/quickshell/mizu/modules/common/functions/` and `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/`, tested via Node in `tests/js/` (`bash tests/test_mizu_js.sh`):

1. **`modules/mizu/quickPanel/QuickPanelMath.js`**:
   - `buzzOffset(axis, buzzT, buzzAmount, buzzPulses, buzzBurstMs, buzzGapMs, buzzHz)`: extracted from `QuickPanel.qml:2059-2074`.
   - `faceCutoffAt(faceWidth, faceHeight, thickness, yaw, pitch, roll, tiltYaw, tiltPitch, tiltRoll, perspective, pose, shownHeight, fit, x, extraPx, turn, PM)` + `faceRevealLeft(...)` + `alertLift(...)`: pure geometry helpers wrapping `PhoneMath.js` (`PM`), extracted from `QuickPanel.qml:1787-1847` (and `LauncherPhone.qml:349-358`).
   - `idleUnloadDecision` / `computeNextUnloadState` or pure timeout helpers if needed for `IdleUnloadGate`.
2. **`modules/mizu/quickPanel/NotificationGrouping.js`**:
   - `groupIdOf(n)`, `groupsOf(list)`, `groupItems(list, gid)`, `groupKeys(list, gid)`, `cardData(g)`, `pruneExpandedGroups(expanded, wantCounts)`, `ago(nowMs, ms)`: extracted from `QuickPanelFace.qml:1653-1784`.
3. **Extended `PhoneRoute.js` tests** (`tests/js/phone-route/route_unit.js` — note `PhoneRoute.js:4` comments mention `tests/route-test/route_unit.js` which doesn't exist yet; create `tests/js/phone-route/route_unit.js` so `test_mizu_js.sh` runs it automatically).
4. **Shared Canvas Brightness Helper (`modules/common/functions/ImageBrightness.js` or keep in `QuickPanelBanner.qml` / `LauncherLcd.qml`)**:
   - Preferably extract `brightness(ctx, x, y, w, h)` to `modules/common/functions/CanvasBrightness.js` (or update `tests/js/ink-test/brightness_unit.js` to test the extracted JS module + `LauncherLcd.qml`) so `QuickPanelBanner.qml` doesn't duplicate `LauncherLcd.qml`'s pixel sampler.

### Seam 2: `QuickPanel.qml` Split into Controller + Lazily Loaded `QuickPanelStage.qml`

#### A. `SettingsService.qml` Addition
Add configurable setting in `SettingsService.qml` defaults:
- `"panel.idleUnloadSec": 300` — seconds after closing the phone before `QuickPanel` and `LauncherPhone` unload their `PanelWindow` + `PhoneBody` + Face scene graph (`0` = never unload, instant-open always).

#### B. Reusable Hybrid Idle Gate: `modules/mizu/phone/PhoneIdleGate.qml`
A small (`~55 LOC`) reusable `QtObject` / `Item` used by both `QuickPanel.qml` and `LauncherPhone.qml`:
- Inputs:
  - `property bool activeUse: false` (e.g., `root.up || root.settingsShown || stageVisible` for `QuickPanel`; `root.open || root.shown` for `LauncherPhone`)
  - `property int timeoutSec: SettingsService.get("panel.idleUnloadSec")`
- Outputs:
  - `property bool loaded: false` — starts `false` at shell startup (cold start saves ~130 MB RSS from idle). Becomes `true` immediately when `activeUse` becomes `true`.
- Behavior:
  - When `activeUse` flips `true`: stop `unloadTimer`, set `loaded = true`.
  - When `activeUse` flips `false`: if `timeoutSec > 0`, start single-shot `unloadTimer` with `interval = timeoutSec * 1000`. When triggered (and `!activeUse`), set `loaded = false`, then trigger a deferred single-shot `gcTimer` (~1500 ms, matching `shell.qml:248-257`) calling `gc()` if available.
  - If `timeoutSec <= 0`: ensure `unloadTimer.stop()` and keep `loaded` once true (or `loaded = true` immediately if configured to never unload).

#### C. `QuickPanel.qml` (Controller, target ~420–500 LOC, Always Resident)
Retains **100% of external API, IPCs, hot-edge windows, and state**:
- Properties kept on `QuickPanel`: `source`, `notificationSource`, `barWindows`, `picker` (check if still needed or kept for compat), `appSource`, `launcher`, `open`, `onScreen` (`stageLoader.item?.winVisible ?? false`), `settingsOpen`, `settingsShown` (`settingsOpen || (stageLoader.item?.settingsShown ?? false)`), `landscape`, `turningBack`, `alertUp`, `alertMode`, `up` (`open || alertUp`), `targetScreen`, `phoneRoute`, `faceScreen`, `routeK`, `routing`, `hotEdge`, `hotWidth`, `hotHeight`, `hotDwell`, `peek`, `peekEff`, `flat2d`, `skipEnter`, config props (`barHeight`, `edgeMargin`, `maxScale`, `bounce`, `headroom`, `railGap`, `tilt*`, `alertMargin`, `buzz*`, `flip*`, `launch*`, `routeMs`, `routeCurve`, `hotBlockedUntil`).
- Owns:
  - `PhoneIdleGate { id: idleGate; activeUse: root.up || root.settingsShown || (stageLoader.item?.windowVisible ?? false) }`
  - `LazyLoader { id: stageLoader; active: idleGate.loaded; QuickPanelStage { controller: root } }`
  - Pending-intent queue (`_pendingAction`) in case `stageLoader.item` is constructed asynchronously or needs post-load calls (`goSettingsPage`, `appsFace.setText`, `appsFace.appendText`, `powerMenuOpen = true`, `onUpChanged`).
    - When `openOn` / `openSettings` / `openAppsOn` / `alert` / `togglePowerOn` runs while cold: first activate `idleGate` (setting `activeUse` path via `open` / `alertUp` / `settingsOpen` or explicit `idleGate.wake()`), then run stage sync either immediately if `stageLoader.item` exists synchronously or inside `stageLoader.onLoaded` / `onItemChanged`.
  - All 6 `IpcHandler`s (`quickpanel`, `launcherphone`, `settings`, `wallpapers`, `power`, `phone`).
  - `Variants { model: Quickshell.screens; PanelWindow { id: hot ... } }` (tiny 360×4 px transparent hot edge).
  - `Connections { target: root.notificationSource ... }` (`onAlerted`, `onToastActiveChanged`).
  - All navigation & command methods (`openOn`, `close`, `openSettings`, `goSettingsPage`, `openWallpapers`, `toggleWallpapersOn`, `openLandscape`, `settingsBack`, `closeSettings`, `alert`, `claim`, `toggleOn`, `goApps`, `openAppsOn`, `toggleAppsOn`, `openAppsMode`, `homeNow`, `back`, `jump`, `runBuiltin`, `goOn`, `togglePowerOn`).

#### D. `QuickPanelStage.qml` (Window + Animations + Bodies, target ~650–800 LOC, Lazily Loaded)
Contains everything visual and animation-heavy that previously lived in `QuickPanel.qml` lines 1113–2743:
- `SystemClock` (`enabled: win.visible`), `perfTick` (`FrameAnimation`), `prepFrames`, `enterAnim`, `exitAnim`, `exitDelay`, `buzzAnim`, `flipPrep`, `flipAnim`, `ring`, `backSettle`, `settingsEnter`, `settingsExit`, `focusTimer`, `landscapeFocus`, `routePrep`, `routeAnim`.
- `PanelWindow { id: catcher }` (click-away window).
- `PanelWindow { id: win }` + `awayArea` + `FocusScope { id: keys }` + `Item { id: stage }` + `Item { id: restRect }` + `PhoneBody { id: phone }` (`QuickPanelFace`, `LauncherFace`) + `railHost` / `railTilt` / `PowerMenu` + `alertTouch` + `SettingsStage { id: sstage }`.
- Syncs cleanly with `controller` (`root.open`, `root.up`, `root.settingsOpen`, `root.faceScreen`, etc.) and handles cold-boot initialization (`Component.onCompleted` reads initial `controller.up` / `controller.settingsOpen` / pending action so first cold open animates smoothly from `enterFrom` / `settingsEnter` without skipping frames or snapping wrongly).

### Seam 3: `LauncherPhone.qml` Hybrid Idle-Unload

`LauncherPhone.qml` is currently 439 LOC. To preserve 100% compatibility with `test_mizu_launcher_phone.py`:
- Keep `LauncherPhone.qml` as the controller (`Scope { id: root }`) with all existing public API (`source`, `quickPanel`, `open`, `shown`, `targetScreen`, `openOn`, `openWithText`, `close`, `toggleOn`, `face`).
- Wrap the heavy `catcher` + `win` (`PanelWindow` + `PhoneBody` + `LauncherFace`) + `SystemClock` inside a `LazyLoader { id: stageLoader; active: idleGate.loaded; sourceComponent: ... }` (or a `LauncherPhoneStage.qml` loaded by `LazyLoader`).
  - Note: Check `test_mizu_launcher_phone.py:28-31`! If we use inline `Component` inside `LauncherPhone.qml` OR extract `LauncherPhoneStage.qml`, verify `test_mizu_launcher_phone.py` still passes (either keep `id: win`, `id: phone`, `id: face`, etc. inside `Component` in `LauncherPhone.qml` or move `win`/`phone`/`face` to `LauncherPhoneStage.qml` and adjust `readonly property var face: stageLoader.item?.face ?? null` + queue `openWithText` if cold). Putting `LauncherPhoneStage.qml` cleanly in `modules/mizu/launcher/` and keeping `LauncherPhone.qml` free of dangling `win.`/`phone.`/`face.` dot-calls naturally satisfies `test_mizu_launcher_phone.py`'s regex (`used - declared == set()`), while we also add an explicit test in `test_mizu_launcher_phone.py` verifying `PhoneIdleGate` / `LazyLoader` presence and cold-open `openWithText` support!

### Seam 4: `QuickPanelFace.qml` Decomposition (Facade + 6 Focused Sub-components)

Keep `QuickPanelFace.qml` (~400 LOC) as the **pure-UI facade** (zero `Quickshell` imports):
- Keeps all existing public properties and signals (preserving `QuickPanelStage` bindings and `test_mizu_l2d.py` contract: `property bool l2dOn`, `signal l2dToggled()`, etc.).
- Keeps `LauncherLcd` wallpaper background (`wallLayer`) and overall 654×1214 card layout coordinates.
- Delegates sections to 6 new pure-UI QML components in `modules/mizu/quickPanel/`:
  1. **`QuickPanelBanner.qml`** (~250 LOC): Banner image, framing, hover `FaceKey` controls (Change/Frame/Reset), Canvas `bannerDark` brightness probe (reusing shared `CanvasBrightness.js` if extracted), rounded mask.
  2. **`QuickPanelHeader.qml`** (~280 LOC): Clock + date (`clockText`, `dateText`), download/upload speed pills, avatar + framing + hover controls, `user@host`, Settings / Refresh / Edit icon buttons.
  3. **`QuickPanelToggles.qml`** (~450 LOC): Built-in toggles + customizable `QuickTiles` grid (`Repeater`), edit mode (move/resize/remove/add/columns), `brightnessMonitors`, volume sliders, `case "l2d"` tile (emit signals up or forward via facade). Note: verify `test_mizu_l2d.py` passes or update cleanly if `case "l2d"` moves to `QuickPanelToggles.qml`.
  4. **`QuickPanelNotifications.qml`** (~550 LOC): Notification card container, `ListModel` diffing (`syncNotifications` powered by `NotificationGrouping.js`), `nowMs` 20s timer (`running: visible`), group expand/collapse, swipe-to-dismiss, "Clear all" staggered exit animation.
  5. **`QuickPanelDialogs.qml`** (~120 LOC): Thin wrapper hosting `NetworkDialog`, `BluetoothDialog`, `VolumeMixerDialog`, `NightLightDialog`, `PowerMenuScrim` and forwarding their open states/signals cleanly.
  6. **`QuickPanelHeadsUp.qml`** (~200 LOC): Heads-up `alertCard`, hover-to-claim timer, close button, click/dismiss signals.

Every extracted component receives explicit inputs/signals (no parent-scope magic ID lookups), preserving `mt.onPicture` / `mt.quickFlat` styling and `PanelActivity` hints.

### Seam 5: `Bar` Idle CPU Audit & Optimization

Before changing any Bar code:
1. Run `scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu` on clean HEAD (`f860256`) to record **exact current RSS & idle CPU** (since `docs/PERFORMANCE.md` baseline is from 2026-10-25 and `Bar.qml` popups already have `LazyLoader`).
2. Compare isolated toggles (e.g., temporary test dir per `docs/PERFORMANCE.md` lines 57-59 with/without `Bar`) to identify what currently consumes QML main-thread / render-thread CPU in `Bar`:
   - Candidates already identified in static audit:
     - `services/ResourceSource.qml`: `FileView` + regex parse on `/proc/stat` and `/proc/meminfo` every 5s **per Bar instance** (`Bar.qml` creates one `ResourceSource` per monitor when resource pill is enabled!). If multi-monitor or even single-monitor, check cost; deduplicating via shared singleton or throttling/only reading `/proc/stat` when visible reduces duplicated work.
     - `modules/mizu/bar/Bar.qml`: `SystemClock { precision: SystemClock.Minutes }` per bar + `TrayCollection.qml` timers/animations + `PrivacyIndicator.qml` / `WeatherIndicator.qml` / `MediaPill.qml` active bindings.
     - `services/ClockService.qml` / `services/SystemStatus.qml` / `services/BatteryAlertService.qml` (`Timer` running checks).
3. Apply **only** optimizations backed by measured before/after numbers in `measure-idle.sh`, and update `docs/PERFORMANCE.md` with the new date and measured table.

---

## 4. Verification Gates

Every phase and the final result MUST pass:
1. `bash tests/run-all.sh` → `failed=0` (and expanded `tests/js/` tests covering `QuickPanelMath.js`, `NotificationGrouping.js`, `PhoneRoute.js`, `CanvasBrightness.js`, plus updated/expanded Python tests).
2. `python3 -I -B scripts/dev/orphans.py quickshell/.config/quickshell/mizu` → empty output (0 orphan files).
3. `python3 -I -B scripts/dev/qml_unresolved.py quickshell/.config/quickshell/mizu` → 0 unresolved names.
4. `scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu` → compare before vs after:
   - At idle (before opening phones, and after `idleUnloadSec` timeout), RSS drop measured and recorded.
   - Idle CPU equal or lower than baseline.
5. **Interactive visual & functional verification in nested niri** (`scripts/dev/nested-shell.sh`):
   - Cold open `QuickPanel` (IPC + hot edge), open `Apps` (`goApps` + type-to-search), flip to `Settings` & back, open `LauncherPhone` (`launcher` & `clipboard`), trigger a `notify-send` alert (`alertUp` + claim + dismiss), wait for `panel.idleUnloadSec` (test with temporary short timeout e.g. `5`s) → verify stage unloads cleanly → re-open cold again without errors/glitches in `nested-shell.sh` log.

---

## 5. Risks & Mitigations

| Risk | Mitigation |
|---|---|
| `LazyLoader` cold-open breaks first-frame animation (`lift` starts wrong, or `appsFace.setText` runs before item exists) | Queue pending post-load action on `QuickPanel`/`LauncherPhone` controller; initialize `stage.lift` / `stage.sPop` in `QuickPanelStage.Component.onCompleted` matching `controller` state. |
| glibc `malloc` retains freed heap pages so RSS barely drops after unload | Measure real RSS with `measure-idle.sh` (both cold-at-boot and post-unload); call `gc()` after unload; document actual RSS numbers honestly in `docs/PERFORMANCE.md`. |
| `PanelWindow` layer/input-mask or `SettingsStage` flip geometry breaks when moving from `QuickPanel` to `QuickPanelStage` | Extract `QuickPanelMath.js` with unit tests first; perform refactor in small commits/phases keeping `qml_unresolved.py` and nested niri checks green at each step. |
| Static regex tests (`test_mizu_l2d.py`, `test_mizu_launcher_phone.py`, `brightness_unit.js`) fail on moved code | Keep public facade signatures on `QuickPanelFace.qml` / `LauncherPhone.qml` or update those tests in the exact TDD step where the code moves. |
