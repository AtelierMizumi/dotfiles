# Mizu v3, track D: The remaining surfaces - Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Launcher, notifications, volume display, lock screen, Settings, password prompt, menus and login look and move like the rest.

**Architecture:** A restyle: functions, services and IPC stay. Each task swaps one surface to track 0's parts and removes the old drawing code.

**Tech Stack:** Track 0's parts, Quickshell session lock, SDDM's QtQuick greeter.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Needs:** track 0. **Branch:** `feat/design-v3-surfaces`. The tasks do not depend on each other.

## Global Constraints

- Work only in this track's worktree. Never edit `.claude/worktrees/quickpanel-split`: it is bound into the running desktop.
- Touch only the files this track owns (spec, "Parts and ownership"). A line needed in `shell.qml` or `SettingsService.qml` goes into the report.
- `SHELL` below is `quickshell/.config/quickshell/mizu`.
- Boxes do not follow data; geometry moves only after a user action: open 520 ms `OutBack` overshoot 0.87, close 240 ms, from `Glass`.
- Test off-screen on the Intel GPU: `scripts/dev/nested-shell.sh start SHELL`, `shot <name>`, `stop`. Check first that no game runs. Give each
  track its own `MIZU_DEV_STATE`.
- Visible text goes through `OneLook.t(english, vietnamese)`. Text from outside the shell uses `textFormat: Text.PlainText`.
- Local commits only, on this track's branch. No push. Run `bash tests/run-all.sh` before each commit: 0 failed.

- The lock screen must never fail open or lock the owner out: its password path is not touched. `system-auth` uses `pam_faillock`, so nobody types a
  password, right or wrong, against the real account.

## Review Focus

- A wrong password, a very long password, Caps Lock, and the fingerprint setting on the lock screen (Task 2).
- Volume keys held down for 5 s: one steady display, no flicker (Task 1).
- niri cannot blur a lock surface: it blurs its own picture (Task 2).
- A notification with 2000 characters, markup or no icon (Task 1).
- Settings at 125 % and 150 % scale: nothing cut off (Task 3).

---

### Task 1: Volume, brightness and notification cards

**Files:** Modify `onScreenDisplay/{OSDIndicator,OSDPopup}.qml`, `notificationPopup/{NotificationPopup,NotificationPopupCard}.qml`. Test
`tests/test_mizu_v3_surfaces.py`.

- [ ] **Step 1: Failing test:** these files contain no `Pill {`, no `shadowOffset`, and keep `textFormat: Text.PlainText`.
- [ ] **Step 2:** The display is one fixed 84 x 224 vertical `GlassSlider` at the right edge; it fades, and only its fill moves. **Step 3:** Cards are 380 wide, two
  lines of text, and grow only when the pointer opens them. **Step 4:** Shots; commit `feat(osd): glass volume display and notification cards`.

### Task 2: Lock screen and login

**Files:** Modify `lock/{LockSurface,LockPanel,LockPlate,LockCalendar,LockLyrics,LockRing,LockPowerKey}.qml`; the theme that `scripts/rice-sddm.sh` installs.

- [ ] **Step 1:** Clock as the desktop's, password field as one `GlassPane`; a wrong password shakes the field by 6 px and says so in words.
- [ ] **Step 2:** `lock/pam` stays byte-identical, and `LockContext.qml` except for the line of Step 3: a test compares them with the branch's base commit.
- [ ] **Step 3:** For tests, `MIZU_DEV_PAM=<dir>` (read only when `MIZU_DEV_STATE` is set; a test asserts that) points `LockContext` at a stub: a PAM service made of
  `pam_permit.so` or `pam_deny.so` alone. This one line is the only change allowed in `LockContext.qml`. Nested: accepted, refused, empty and 200 character input. The owner
  checks the real password, both monitors and unlocking after the screen was off.
- [ ] **Step 4:** SDDM uses the same look without Quickshell parts; preview with `sddm-greeter-qt6 --test-mode`. Installing needs `sudo`: hand the line to the
  owner. Commit `feat(lock): glass lock screen and login`.

### Task 3: Settings

**Files:** Modify `settings/*.qml`; delete `SettingsLook.qml` when unused.

- [ ] **Step 1:** Replace chips, switches, sliders and cards by track 0's controls. **Step 2:** Add: reduced motion, bar style `glass`, tile order, slot modules of
  the bar. **Step 3:** Every setting that exists today is still reachable: a test compares the set of `SettingsService` keys used before and after.
- [ ] **Step 4:** Shots of all eight pages, light and dark, at 100 % and 150 %. Commit `feat(settings): glass settings`.

### Task 4: Launcher, prompt, menus

**Files:** Modify `launcher/*.qml`, `polkit/{PolkitDialog,PolkitPrompt}.qml`, `SHELL/ReloadPopup.qml`, `SHELL/modules/common/widgets/TrayMenuRow.qml`.

- [ ] **Step 1:** Results sit in fixed rows: typing changes the content, not the frame. **Step 2:** The password prompt grows from the centre and keeps its size
  through a wrong password. **Step 3:** Delete `Pill.qml` and other parts that `scripts/dev/orphans.py` reports, but not what the old bar still uses.
- [ ] **Step 4:** Add the files to `V3_FILES`; commit `feat(shell): move the launcher, prompt and menus to glass`.
