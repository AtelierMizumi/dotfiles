# Mizu QuickPanel Refactor & Idle Performance — Implementation Plan

> **For Gemini Neon**: Follow strict **TDD (`RED → GREEN → REFACTOR`)** and `docs/superpowers/specs/2026-12-04-quickpanel-perf-refactor-design.md`. Run verification gates after every phase. Do NOT commit or push unless the user explicitly asks.

**Goal**: Split `QuickPanel.qml` (2,743 LOC) and `QuickPanelFace.qml` (2,744 LOC) into modular QML + testable JS components, implement hybrid idle-unload (`panel.idleUnloadSec`, default 300s) on `QuickPanel` and `LauncherPhone`, and audit/optimize `Bar` idle CPU based on real measurements.

**Tech Stack**: QML (Qt 6 / Quickshell), JavaScript (`.pragma library`, tested with `node`), Python `unittest`, Bash (`tests/run-all.sh`, `scripts/dev/measure-idle.sh`).

---

## Phase 0: Baseline Measurement (Before Any Edits)

### Task 0.1: Verify clean test suite & record current idle baseline
1. Run all existing checks:
   ```bash
   bash tests/run-all.sh
   python3 -I -B scripts/dev/orphans.py quickshell/.config/quickshell/mizu
   python3 -I -B scripts/dev/qml_unresolved.py quickshell/.config/quickshell/mizu
   ```
   Expected: `failed=0`, empty orphans output, 0 unresolved QML symbols.
2. Run idle benchmark twice to confirm stability:
   ```bash
   scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu
   scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu
   ```
3. Also measure without `Bar` (using a temp symlink directory in `/tmp`, cleaned up immediately after) to see how much idle CPU `Bar` actually still uses on current HEAD (`f860256`).
4. Record the measured baseline numbers (`RSS`, `cpu%`, `threads`, `children`, busiest threads) in `~/.local/state/agent-artifacts/dotfiles/2026-12/perf-baseline.md` (Tier 2).

---

## Phase 1: Extract Pure JS Logic + Node Unit Tests (TDD)

Keep `QuickPanel.qml` and `QuickPanelFace.qml` behavior identical while moving pure math/grouping logic into `.js` files covered by `tests/js/`.

### Task 1.1: Unit tests for `PhoneRoute.js`
**Files:**
- Create: `tests/js/phone-route/route_unit.js`
- Reference: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/PhoneRoute.js`

1. Write `tests/js/phone-route/route_unit.js` testing `open`, `top`, `floor`, `go` (no duplicates, popping back to existing entry), `back` (returns `{ state, closed }`), `home`, `byNumber(1..5)`, `startsSearch`. (Check how `tests/js/brightness-math/brightness_math_unit.js` strips `.pragma library` or loads QML JS in Node.)
2. Run `bash tests/test_mizu_js.sh` → expect PASS for existing `PhoneRoute.js` functions.

### Task 1.2: Extract `QuickPanelMath.js` (TDD)
**Files:**
- Create: `tests/js/quick-panel-math/quick_panel_math_unit.js`
- Create: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanelMath.js`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanel.qml`
- Modify (optional shared helper): `quickshell/.config/quickshell/mizu/modules/mizu/launcher/LauncherPhone.qml`

1. **RED**: Write `tests/js/quick-panel-math/quick_panel_math_unit.js` importing `QuickPanelMath.js` and `PhoneMath.js`:
   - Test `buzzOffset`: returns `0` when `buzzT <= 0` or `buzzAmount === 0`, returns `0` during quiet gap between bursts, returns bounded non-zero oscillation during burst, axis phase differs between `0` and `1`.
   - Test `faceCutoffAt`, `faceRevealLeft`, `alertLift`: verify finite positive bounds for standard `654x1214` phone geometry (`yaw=33, pitch=18, roll=0`, flat `0,0,0`, `den === 0` fallback returns `faceHeight`).
   - Test `shouldUnloadAfterIdle(activeUse, timeoutSec)`: returns `false` when `activeUse` is true or `timeoutSec <= 0`, returns `true` when `!activeUse && timeoutSec > 0`.
2. Run `node tests/js/quick-panel-math/quick_panel_math_unit.js` → verify FAIL (file missing).
3. **GREEN**: Implement `QuickPanelMath.js` with `.pragma library` and `.import "../../common/functions/PhoneMath.js" as PM` (ensure Node loader in test handles `.pragma library` / `.import` the same way existing tests in `tests/js/lib/` do — inspect `tests/js/lib/` first!).
4. Run `bash tests/test_mizu_js.sh` → verify PASS.
5. **REFACTOR**: Wire `QuickPanel.qml` (`buzzOffset`, `faceCutoffAt`, `faceRevealLeft`, `alertLift`) and `LauncherPhone.qml` (`faceCutoffAt`) to call `QuickPanelMath.js`.
6. Run `bash tests/run-all.sh` and `qml_unresolved.py` → verify 0 errors.

### Task 1.3: Extract `NotificationGrouping.js` (TDD)
**Files:**
- Create: `tests/js/notification-grouping/grouping_unit.js`
- Create: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/NotificationGrouping.js`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanelFace.qml`

1. **RED**: Write `tests/js/notification-grouping/grouping_unit.js` covering:
   - `groupIdOf({ app: "Discord", key: "1" }) === "Discord"` and fallback `"#1"` when `app === ""`.
   - `groupsOf(list)` preserves newest-group-first order, aggregates `count`, computes `max(urgency)`, keeps `n` as first (newest) item.
   - `groupItems(list, gid)` & `groupKeys(list, gid)` filtering.
   - `cardData(g)` omits raw `index` field and outputs exact expected keys (`gid`, `key`, `app`, `title`, `body`, `time`, `urgency`, `icon`, `groupCount`).
   - `pruneExpandedGroups(expanded, wantCounts)` drops groups with `count <= 1` and preserves `count > 1` without mutating input.
   - `ago(nowMs, ms)`: `<60s -> "now"`, `<1h -> "Xm"`, `<1d -> "Xh"`, `>=1d -> "Xd"`, clamps negative delta to `"now"`.
2. Run `node tests/js/notification-grouping/grouping_unit.js` → verify FAIL.
3. **GREEN**: Create `NotificationGrouping.js` (`.pragma library`). Run `bash tests/test_mizu_js.sh` → verify PASS.
4. **REFACTOR**: Replace inline grouping functions in `QuickPanelFace.qml` (lines 1653–1784) with delegates to `NotificationGrouping.js`. Verify `bash tests/run-all.sh`.

### Task 1.4: Extract `CanvasBrightness.js` (TDD)
**Files:**
- Create: `quickshell/.config/quickshell/mizu/modules/common/functions/CanvasBrightness.js`
- Modify: `tests/js/ink-test/brightness_unit.js`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanelFace.qml`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/launcher/LauncherLcd.qml`

1. Inspect `LauncherLcd.qml` and `QuickPanelFace.qml` `brightness(ctx, x, y, w, h)` functions to confirm they are identical.
2. **RED**: Update `tests/js/ink-test/brightness_unit.js` to also test `CanvasBrightness.js` (expect FAIL before creating file).
3. **GREEN**: Extract `brightness(ctx, x, y, w, h)` into `CanvasBrightness.js`, call it from `QuickPanelFace.qml` and `LauncherLcd.qml`.
4. Verify `bash tests/test_mizu_js.sh` and `bash tests/run-all.sh` pass.

---

## Phase 2: Split `QuickPanelFace.qml` into Focused Sub-components (Keeping Facade)

Decompose `QuickPanelFace.qml` (2,744 LOC → ~380 LOC facade) without altering its external properties/signals/types.

### Task 2.1: Add QML Face Structural Verification Test (TDD Guard)
**Files:**
- Create: `tests/test_mizu_quick_panel.py`

1. **RED**: Write `tests/test_mizu_quick_panel.py` verifying:
   - `QuickPanelFace.qml` declares the required public properties & signals (`l2dOn`, `l2dToggled`, `powerMenuOpen`, `networkDialogOpen`, `bluetoothDialogOpen`, `nightLightDialogOpen`, `audioDialogKind`, `closeDialogs()`, `togglePowerMenu()`).
   - Extracted sub-components (`QuickPanelBanner.qml`, `QuickPanelHeader.qml`, `QuickPanelToggles.qml`, `QuickPanelNotifications.qml`, `QuickPanelDialogs.qml`, `QuickPanelHeadsUp.qml`) exist and stay under reasonable size (e.g. `<= 700` lines each), and `QuickPanelFace.qml` is `<= 650` lines.
   - Any over-picture text checks (`mt.onPicture` vs `textWhite`) cover `QuickPanelBanner.qml` and `QuickPanelHeader.qml` too (`tests/test_mizu_tokens_used.py`).
2. Run `python3 -m unittest tests/test_mizu_quick_panel.py` → verify FAIL (files don't exist yet).

### Task 2.2: Extract `QuickPanelBanner.qml` & `QuickPanelHeader.qml`
1. Extract banner block (`QuickPanelFace.qml:438-730` + `FaceKey` component `356-437` or shared `FaceKey.qml` if used by both banner & avatar) into `QuickPanelBanner.qml`.
   - Note: `bannerDark` computed by `CanvasBrightness.js` is exposed as `readonly property bool bannerDark` so `QuickPanelHeader.qml` (clock, date, internet speed) receives `bannerDark` cleanly.
2. Extract clock/date/speed/avatar/user@host/Settings-Refresh-Edit row (`QuickPanelFace.qml:731-1112`) into `QuickPanelHeader.qml`.
3. Wire both inside `QuickPanelFace.qml`, preserving exact geometry (`x`, `y`, `width`, `height`), `renderScale`, `mt.quickFlat`, and hover/focus signals.
4. Run `orphans.py`, `qml_unresolved.py`, `test_mizu_tokens_used.py`.

### Task 2.3: Extract `QuickPanelToggles.qml`, `QuickPanelNotifications.qml`, `QuickPanelDialogs.qml`, `QuickPanelHeadsUp.qml`
1. Extract toggles + tile grid + edit controls + sliders (`QuickPanelFace.qml:1113-1627`) into `QuickPanelToggles.qml`.
   - Note for `tests/test_mizu_l2d.py`: keep `property bool l2dOn` and `signal l2dToggled()` on `QuickPanelFace.qml`, and either keep the tile switch helper or update `test_mizu_l2d.py:200-204` to check `QuickPanelToggles.qml` for `case "l2d"` while checking `QuickPanelFace.qml` for the facade property/signal. **Prefer keeping `test_mizu_l2d.py` cleanly updated if `case "l2d"` moves to `QuickPanelToggles.qml`**, and verify `python3 -m unittest tests/test_mizu_l2d.py`.
2. Extract notifications list, `ListModel`, `NotificationGrouping.js` sync, 20s `Timer` (`running: root.visible`), group expand/collapse, clear-all animation (`QuickPanelFace.qml:1628-2437`) into `QuickPanelNotifications.qml`.
3. Extract dialogs + `PowerMenuScrim` (`QuickPanelFace.qml:2438-2535`) into `QuickPanelDialogs.qml` (preserving `closeDialogs()`).
4. Extract heads-up alert card (`QuickPanelFace.qml:2536-2744`) into `QuickPanelHeadsUp.qml`.
5. Run `python3 -m unittest tests/test_mizu_quick_panel.py`, `bash tests/run-all.sh`, `orphans.py`, `qml_unresolved.py` → all GREEN.
6. Smoke-check UI rendering in nested niri (`scripts/dev/nested-shell.sh start ...`, open QuickPanel, inspect tiles, banner, notifications, dialogs, heads-up, then `stop`).

---

## Phase 3: `PhoneIdleGate` + Split `QuickPanel.qml` & `LauncherPhone.qml`

### Task 3.1: Add `panel.idleUnloadSec` setting & `PhoneIdleGate.qml` (TDD)
**Files:**
- Modify: `quickshell/.config/quickshell/mizu/services/SettingsService.qml`
- Create: `quickshell/.config/quickshell/mizu/modules/mizu/phone/PhoneIdleGate.qml`
- Extend: `tests/test_mizu_quick_panel.py` (or `tests/js/` for pure gate state logic)

1. **RED**: Add test assertions checking `"panel.idleUnloadSec": 300` in `SettingsService.qml` and `PhoneIdleGate.qml` existence + properties (`activeUse`, `timeoutSec`, `loaded`, `wake()`).
2. Run test → verify FAIL.
3. **GREEN**:
   - Add `"panel.idleUnloadSec": 300` to `SettingsService.qml` under `panel.*`.
   - Implement `PhoneIdleGate.qml` (`Scope` or `Item` with `property bool activeUse: false`, `property int timeoutSec: SettingsService.get("panel.idleUnloadSec")`, `property bool loaded: false`, `unloadTimer`, `gcTimer` calling `gc()`).
   - Ensure:
     - When `timeoutSec <= 0` and `loaded` becomes `true`, it never unloads (and if `timeoutSec <= 0` at startup, optionally stay `false` until first open or keep `loaded = true`—starting `false` until first open and never unloading once opened is simplest and still saves boot RAM, or follow `timeoutSec === 0` = keep resident; document choice clearly).
     - Calling `wake()` sets `loaded = true` and stops `unloadTimer`.
4. Verify tests pass.

### Task 3.2: Split `QuickPanel.qml` into Controller + `QuickPanelStage.qml` (TDD)
**Files:**
- Create: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanelStage.qml`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/quickPanel/QuickPanel.qml`
- Modify: `tests/test_mizu_quick_panel.py`

1. **RED**: Expand `tests/test_mizu_quick_panel.py` to verify:
   - `QuickPanel.qml` stays `<= 600` LOC, contains `LazyLoader` + `PhoneIdleGate`, keeps all external entry points (`openOn`, `close`, `toggleOn`, `openSettings`, `goSettingsPage`, `openWallpapers`, `toggleWallpapersOn`, `openAppsOn`, `toggleAppsOn`, `openAppsMode`, `homeNow`, `back`, `jump`, `goOn`, `togglePowerOn`, `alert`, `claim`) and all 6 `IpcHandler` targets (`quickpanel`, `launcherphone`, `settings`, `wallpapers`, `power`, `phone`).
   - `QuickPanelStage.qml` contains `PanelWindow` (`id: win`, `id: catcher`), `PhoneBody`, `QuickPanelFace`, `LauncherFace`, `SettingsStage`, `PowerMenu`, `SystemClock`.
2. Run test → verify FAIL.
3. **GREEN**:
   - Move `catcher`, `win`, `clock`, `perfTick`, `prepFrames`, animations (`enterAnim`, `exitAnim`, `exitDelay`, `buzzAnim`, `flipPrep`, `flipAnim`, `ring`, `backSettle`, `settingsEnter`, `settingsExit`, `focusTimer`, `landscapeFocus`, `routePrep`, `routeAnim`), `stage`, `phone`, `panelFace`, `appsFace`, `powerRail`, `alertTouch`, `sstage` into `QuickPanelStage.qml` with `required property var controller`.
   - On `QuickPanelStage.qml`, add `readonly property bool windowVisible: win.visible`, `readonly property bool settingsShown: sstage.shownOpacity > 0.001`, and helper methods called by controller (`applyOpen()`, `applyClose()`, `applyTurnTo(p)`, `applyCloseSettings()`, `applyOpenLandscape(kind, wasOpen, hadVisible)`, `applyBuzz(delayMs)`, `syncFaceRoute()`, `resetAppsFace()`, `appendAppsText(text)`, `setAppsText(text)`, `goSettingsPage(name)`, `setPowerMenuOpen(on)`, `closeQuickDialogs()`).
   - Handle cold-open intent cleanly on `QuickPanel.qml`: if `stageLoader.item` is `null` when an action runs, set `pendingStageOps` / state flags, call `idleGate.wake()`, and flush `pendingStageOps` inside `stageLoader.onLoaded` (and also immediately if `stageLoader.item` already exists synchronously!).
   - In `QuickPanelStage.Component.onCompleted`: ensure initial visual state matches `controller.up` / `controller.settingsOpen` (e.g., if opened cold via `openOn()`, `stage.lift = stage.enterFrom`, `stage.tilt = 1`, `enterAnim.restart()`; if opened cold via `openSettings()`, `stage.flip = 1`, `stage.sPop = 0`, `stage.sTilt = 1`, `stage.sAlpha = 0`, `settingsEnter.restart()`).
4. **VERIFICATION**:
   - Run `bash tests/run-all.sh`, `orphans.py`, `qml_unresolved.py`.
   - Test every flow in nested niri (`scripts/dev/nested-shell.sh`):
     - Cold start RSS check via `measure-idle.sh` (notice `QuickPanel` not yet built!).
     - Cold open `ipc call quickpanel toggle` → verify smooth bounce-up, no jump/cut.
     - Type a letter → transitions to `Apps`, filter works, Escape closes.
     - `ipc call launcherphone mode emoji` when cold → opens directly to `Apps` with `"emoji "` seeded!
     - `ipc call settings page appearance` when cold → opens `Settings` directly on Appearance!
     - `notify-send "Test" "Body"` when cold → rises to `alertLift`, buzzes, click claims, swipe down hides.
     - Set temporary short `panel.idleUnloadSec` (e.g. `5`s via settings or test) → close panel → wait 6s → verify unload occurs with zero errors in log → open again cold → verify clean rebuild!

### Task 3.3: Apply Hybrid Idle-Unload to `LauncherPhone.qml` (TDD)
**Files:**
- Create: `quickshell/.config/quickshell/mizu/modules/mizu/launcher/LauncherPhoneStage.qml`
- Modify: `quickshell/.config/quickshell/mizu/modules/mizu/launcher/LauncherPhone.qml`
- Modify: `tests/test_mizu_launcher_phone.py`

1. **RED**: Update `tests/test_mizu_launcher_phone.py` to assert `PhoneIdleGate` and `LazyLoader` usage in `LauncherPhone.qml` and ensure `LauncherPhoneStage.qml` preserves `win`, `phone`, `face`, `catcher`, `clock` lifecycle.
2. Run `python3 -m unittest tests/test_mizu_launcher_phone.py` → verify FAIL.
3. **GREEN**:
   - Extract `catcher`, `win`, `clock`, `enterAnim`, `exitDelay`, `exitAnim`, `focusTimer`, `PhoneBody`, `LauncherFace` into `LauncherPhoneStage.qml` with `required property var controller`.
   - Keep `LauncherPhone.qml` as lightweight controller with `PhoneIdleGate` + `LazyLoader` + queued pending text for `openWithText(screen, text)` when cold.
4. Run `bash tests/run-all.sh`, `orphans.py`, `qml_unresolved.py`, and test `ipc call mizu launcher` + `ipc call mizu clipboard` in nested niri (cold open + warm re-open + post-idle cold re-open).

---

## Phase 4: `Bar` Idle CPU Audit & Optimization (Data-Driven)

Do NOT guess what uses idle CPU in `Bar`—measure first!

### Task 4.1: Profile `Bar` Idle CPU Breakdown
1. Using `scripts/dev/measure-idle.sh` and temporary stripped `shell.qml` test copies in `/tmp` (clean up after):
   - Compare: (a) Full shell (now with cold-unloaded phones), (b) Without `bars` `Variants`, (c) With `bars` but `ResourceSource` disabled / shared.
2. Identify the actual top CPU consumers on the `quickshell` thread and `QSGRender*` threads.
   - Check candidates:
     - `services/ResourceSource.qml` (5s `FileView.reload()` + regex matching per monitor bar; if single/multi-monitor, consider consolidating into a singleton or `wanted` gating + cheaper parsing).
     - `modules/mizu/bar/Bar.qml` `SystemClock` / `TrayCollection.qml` timers/animations / `Status_Bar.qml` active bindings.
     - `services/BatteryAlertService.qml` / `services/ClockService.qml` / `services/WeatherCardService.qml` timers if any fire repeatedly.

### Task 4.2: Implement Targeted Bar Optimization (TDD where logic changes)
1. For any pure JS or service logic changes (e.g., sharing `ResourceSource` or simplifying proc parsing), write unit tests first (`RED → GREEN`).
2. Apply only optimizations that produce measurable reduction in `measure-idle.sh` without breaking Bar UX.

---

## Phase 5: Final Verification & Documentation

1. Run full verification suite after the final edit:
   ```bash
   bash tests/run-all.sh
   python3 -I -B scripts/dev/orphans.py quickshell/.config/quickshell/mizu
   python3 -I -B scripts/dev/qml_unresolved.py quickshell/.config/quickshell/mizu
   ```
   Confirm `failed=0`, `0` orphans, `0` unresolved symbols.
2. Measure final idle RSS and CPU (`scripts/dev/measure-idle.sh quickshell/.config/quickshell/mizu`) — both cold-at-boot and after opening + closing + waiting past `idleUnloadSec`.
3. Update `docs/PERFORMANCE.md` with the new date (`2026-12-04`), updated measurement table (before vs after, cold idle vs warm loaded vs post-unload), and summary of `PhoneIdleGate` + modular `QuickPanel` architecture.
4. Check `git status` and `git diff --stat` — verify no stray temp files, no `*.bak*`, no Plasma changes, and report exact test/benchmark outputs to the user (still do NOT commit without explicit approval).
