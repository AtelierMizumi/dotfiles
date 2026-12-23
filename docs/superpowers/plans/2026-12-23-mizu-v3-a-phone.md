# Mizu v3, track A: Phone control centre and side panels - Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Twelve tiles the owner really uses, each opening a working panel beside the phone.

**Architecture:** Small services wrap the command line tools; their text parsing is pure JavaScript, tested with captured output. The control centre only
draws a catalogue. One `GrowPanel` lives in the phone's window, which already covers the screen.

**Tech Stack:** Track 0's parts, `dns`, `warp-cli`, `tailscale`, `waydroid`, `fcitx5-remote`, `niri-display-mode`, PipeWire.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Needs:** track 0. **Branch:** `feat/design-v3-phone`.

## Global Constraints

- Work only in this track's worktree. Never edit `.claude/worktrees/quickpanel-split`: it is bound into the running desktop.
- Touch only the files this track owns (spec, "Parts and ownership"). A line needed in `shell.qml` or `SettingsService.qml` goes into the report.
- `SHELL` below is `quickshell/.config/quickshell/mizu`.
- Boxes do not follow data; geometry moves only after a user action: open 520 ms `OutBack` overshoot 0.87, close 240 ms, from `Glass`.
- Test off-screen on the Intel GPU: `scripts/dev/nested-shell.sh start SHELL`, `shot <name>`, `stop`. Check first that no game runs. Give each
  track its own `MIZU_DEV_STATE`.
- Visible text goes through `OneLook.t(english, vietnamese)`. Text from outside the shell uses `textFormat: Text.PlainText`.
- Local commits only, on this track's branch. No push. Run `bash tests/run-all.sh` before each commit: 0 failed.

## Review Focus

- A tool that is missing, hangs or needs a password: the tile is hidden or shows the error, the shell never waits for it (Task 1).
- Waydroid with a game open: stopping asks first and names what will close (Task 3).
- "Laptop only" while the phone stands on the external monitor: the phone comes back on the laptop (Task 3).
- A hold that ends outside the tile: opens nothing and toggles nothing (Task 2).
- Two quick taps on DNS / VPN: the last one wins, no two profiles at once (Task 1).

---

### Task 1: Services behind the new tiles

**Files:** Create `SHELL/services/{VpnService,EqService,InputMethodService,DisplayModeService,WaydroidService,QuietTimer}.qml` and
`SHELL/services/ToggleParse.js`. Test `tests/js/toggle-parse/test.js` with captured output in `tests/js/toggle-parse/fixtures/`.

**Interfaces:**
- `ToggleParse.warp(text) -> "on" | "off" | "missing"`, `.tailscale(json) -> { state, name }`, `.dns(text) -> string` (profile id, "" for the network's own),
  `.waydroid(text) -> { session, container }`, `.fcitx(text) -> string`, `.eq(sinks) -> [{ device, presets: [{ id, label }] }]`,
  `.quietUntil(choice, now) -> ms` with choice `"hour"` or `"morning"` (07:00).
- Every service: `property bool available`, `property bool busy`, `property string error`, `function refresh()`. In addition:
  `VpnService.active` ("", "nextdns", "warp", "tailscale") and `.use(id)`; `EqService.presets`, `.current`, `.use(id)`, `.next()`;
  `InputMethodService.current`, `.use(id)`, `.next()`; `DisplayModeService.mode`, `.use("pc"|"extend"|"mirror"|"second")`;
  `WaydroidService.running`, `.start()`, `.stop()`, `.openApp(id)`; `QuietTimer.start(choice)`, `.cancel()`, `.until`.

- [ ] **Step 1:** Capture the real output of each tool, read-only (`warp-cli status`, `tailscale status --json`, `dns status`, `waydroid status`,
  `fcitx5-remote -n`). Remove addresses, names and profile ids before saving a fixture.
- [ ] **Step 2: Failing tests.** One per state per tool, plus empty text and an error text for each. For `eq`: `ath_m40x_neutral_eq`,
  `ath_m40x_harman_modern`, `ath_m40x_raw` group under one device with labels Neutral, Harman, No EQ; the two `_unbalanced` sinks add "Unbalanced"; HDMI and
  the laptop speaker are devices with one preset. For `quietUntil`: at 23:10 "morning" is 07:00 the next day; at 05:00 it is 07:00 the same day.
- [ ] **Step 3:** Implement the parsers, then the services. Refresh only while the phone is open, at most every 5 s, each command under `timeout 3`.
  `VpnService.use` runs one step after another: turn the old one off, then the new one on; a newer call cancels the rest of an older one.
- [ ] **Step 4:** Pass. Commit `feat(services): read and switch VPN, EQ, input method, displays and Waydroid`.

### Task 2: The control centre

**Files:** Rewrite `SHELL/modules/mizu/oneplus/OnePlusControl.qml`. Create `SHELL/modules/mizu/oneplus/TileCatalog.js`. Test
`tests/js/tile-catalog/test.js`, extend `tests/test_mizu_oneplus.py`.

**Interfaces:** `TileCatalog.order(saved, available) -> [id]` with ids `vpn, eq, mic, screens, game, typing, quiet, eyes, capture, l2d, waydroid, phone`.

- [ ] **Step 1: Failing test:** `[]` gives the twelve in the spec's order; unknown and repeated ids are dropped; an unavailable id is left out; new ids
  missing from `saved` join at the end.
- [ ] **Step 2:** Lay out as mockup v3 on the 420 x 917 display: side margin 22, gap 12, top row 180 high, player 136, tiles 78 in four columns.
- [ ] **Step 3:** Remove the row of pinned toggles and move `control.pinned` into `control.tiles` once, on load; "pin" in Settings now shows or hides a tile through `control.tiles`. Wire tap and hold from the spec's table. The player keeps previous, pause and next, and drops the dot matrix.
- [ ] **Step 4:** Nested shots: all off, all on, long song title, no Bluetooth adapter. Commit `feat(phone): rebuild the control centre`.

### Task 3: Panels beside the phone

**Files:** Create `SHELL/modules/mizu/oneplus/SidePanel.qml` and `SHELL/modules/mizu/oneplus/panels/{Vpn,Sound,Mic,Screens,Game,Typing,Quiet,Eyes,Capture,Live2d,
Waydroid,Phone,Wifi,Bluetooth}Panel.qml`. Modify `OnePlusWindow.qml`, `OnePlusDisplay.qml`. Delete `OnePlusDialogs.qml` and what
`scripts/dev/orphans.py` then reports in `quickPanel/`. Test `tests/test_mizu_side_panel.py`.

**Interfaces:** `phone.win.side.show(id, tileItem)`, `phone.win.side.hide()`; every panel is `Item { required property var phone; implicitHeight }`, 316 wide.

- [ ] **Step 1: Failing test:** every id of `TileCatalog` and `wifi`, `bluetooth` has a panel file; `SidePanel` uses `GrowPanel`; no panel starts a process itself.
- [ ] **Step 2:** Put `SidePanel` in the phone window beside `stage`, with its own blur region and mouse area, so a click on it does not close the
  phone. Escape and turning the phone close the panel first.
- [ ] **Step 3:** Build the panels from `GlassRow` and `GlassSlider`. Move the behaviour of the old Wi-Fi, Bluetooth, mixer and Night Light dialogs
  over completely: password entry, scan, per-app volume, schedule.
- [ ] **Step 4:** Waydroid's stop turns the row into "Close <n> apps and stop?" for 5 s; only a second click stops. Until track F lands, the Phone
  panel says how to connect the phone.
- [ ] **Step 5:** Nested: open each of the 14 panels by hold and by right click, shot each, move from one tile to another while open. Commit
  `feat(phone): open tile details beside the phone`.

### Task 4: Order, and the other pages

**Files:** Modify `OnePlusControl.qml`, `OnePlusHome.qml`, `OnePlusNotes.qml`, `OnePlusDrawer.qml`, `OnePlusPower.qml`, `OnePlusCast.qml`, `OnePlusHud.qml`.

- [ ] **Step 1:** The pencil starts edit mode: drag to reorder, tap the badge to hide, a tray of hidden tiles below; saved in `control.tiles`.
- [ ] **Step 2:** Move the pages to `Glass` parts and delete `OneGlass.qml` and `OneSlider.qml` once unused. Add the finished files to `V3_FILES`.
- [ ] **Step 3:** Measure as in track 0, Task 1 (nested, seeded, fake player), with the phone open. Report the numbers. Commit `feat(phone): reorder tiles and finish the glass pages`.
