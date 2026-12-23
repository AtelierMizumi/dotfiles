# Mizu v3, track 0: Foundation - Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The shared glass parts that every other track builds on, proven sharp in niri and measured.

**Architecture:** A `Glass` singleton holds colours, sizes and motion, derived from `Tokens`. `GlassPane` draws fill, corner and border in one
distance-field shader. `GrowPanel` and `Slot` carry the two rules about size, so that the tracks cannot get them wrong.

**Tech Stack:** Quickshell 0.3.2, Qt 6.12.1 (`qsb` from `/usr/lib/qt6/bin`), niri 26.04, Python unittest, node tests in `tests/js`.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Runs:** first and alone. Tracks A to D start from its last commit. E and F do not wait for it.

## Global Constraints

- Work only in this track's worktree. Never edit `.claude/worktrees/quickpanel-split`: it is bound into the running desktop.
- Touch only the files this track owns (spec, "Parts and ownership"). A line needed in `shell.qml` or `SettingsService.qml` goes into the report.
- `SHELL` below is `quickshell/.config/quickshell/mizu`.
- Boxes do not follow data; geometry moves only after a user action: open 520 ms `OutBack` overshoot 0.87, close 240 ms, from `Glass`.
- Test off-screen on the Intel GPU: `scripts/dev/nested-shell.sh start SHELL`, `shot <name>`, `stop`. Check first that no game runs. Give each
  track its own `MIZU_DEV_STATE`.
- Visible text goes through `OneLook.t(english, vietnamese)`. Text from outside the shell uses `textFormat: Text.PlainText`.
- Local commits only, on this track's branch. No push. Run `bash tests/run-all.sh` before each commit: 0 failed.

- This track alone may edit `shell.qml`, `SettingsService.qml`, `Theme*.qml`, `Tokens.qml` and the niri config.

## Review Focus

- A fractional monitor scale (1.25): panes still start and end on whole device pixels (Task 2).
- A pane smaller than twice its radius, or with zero width: draws a pill or nothing, no NaN (Task 2).
- A panel opened, then closed or moved to another button before it has finished: continues from where it is, no jump (Task 4).
- A tile near the top or bottom of the screen: its panel stays inside (Task 4).
- A value wider than its slot was sized for: it fades at the edge, it never pushes (Task 3).

---

**Every new worktree** starts with `cp <this worktree>/pipewire/clean-voice-pvad/libclean_voice_pvad.so pipewire/clean-voice-pvad/` (built, not in git); without it
seven microphone tests fail. Then `bash tests/run-all.sh` must report 0 failed before any work.

### Status, 2026-12-23

Tasks 0 and 2 to 6 are done; of Task 1 only the official CPU baseline is open (it needs the game closed). What differs from the text below, and what the tracks
have to know:

- **Blur:** the inset region passed on all three layers at 100, 125 and 150 % (`scripts/dev/blur-proof.sh [dir] [scale]`). Use
  `BackgroundEffect.blurRegion: pane.blurRegion`. niri blurs the wallpaper alone then, not the windows, which is the cheap kind. There is no niri rule, and must not be one:
  it hid the bar and all windows behind the phone's screen-wide window.
- **Cost:** still glass is free, every redraw on it is not. The load comes from three things that redraw all the time: the song dots (60 a second), the old lyrics
  (30) and the old clock (10). Count again with `scripts/dev/count-frames.sh`. Over Live2D a widget should use the tint without blur.
- `GlassPane` takes its pixel size from the shader itself, there is no `dpr` property. Shader checksums are in `scripts/dev/shaders.sha256`.
- `GrowPanel.openFrom(item, content, place)`, where `place(height)` returns the target rect (`GrowMath.beside`, `below`, `above`).
- Also there: `GlassText`, `GlassIcon`, `PressArea` (tap or hold), `FocusMark`, `SlotText.percent` and `.count`. `scripts/dev/glass-gallery.sh <out.png> [scale]
  [page]` draws all parts on the CPU, also while a game runs.
- `OneLook` and `SettingsLook` were *not* turned into aliases: their "on" is a blue fill under white glyphs, white would hide them. Tracks A and D replace them with
  the controls that use them. The move of `control.pinned` goes to track A, which owns the tile names.
- No `--seed`: the nested shell is set up over IPC (`toggle`, not `show`: qs keeps that name). `nested-shell.sh player` is the silent player.

### Task 0: A base the tracks can start from

- [ ] **Step 1:** With the owner's permission for local commits: on `feat/design-v3`, commit the work copied from `quickpanel-split` (11 files) as
  `wip(shell): carry over the pending bar and dialog changes`, then these documents as `docs(v3): add the design and the plans`. Nothing is pushed, and
  `quickpanel-split` keeps its own uncommitted copy.
- [ ] **Step 2:** `bash tests/run-all.sh`: 0 failed.

### Task 1: Baseline and the cause of the CPU load

**Files:** Read `scripts/dev/measure-idle.sh`. Modify `scripts/dev/nested-shell.sh` (`start --seed <dir>`, `player`), `tests/test_dev_nested.sh`. Create
`scripts/dev/fake-player.py` and `~/.local/state/agent-artifacts/dotfiles/2026-12/design-v3/baseline.md` (not in git).

**Interfaces:** Produces the numbers every track is compared with, and the name of the biggest cost.

- [ ] **Step 1:** The baseline comes from the *live* session, read-only (`/proc/<pid>/stat`), with no game running: 60 s of `qs` and `niri` CPU (share of one
  core), `qs` memory and `spectrum.py` CPU, in three states: idle and silent; music playing with nothing open; phone open. Ask the owner for the states.
- [ ] **Step 2:** The nested shell has a private D-Bus and HOME, so no player and none of the owner's settings reach it. Add `--seed` (copies a settings
  directory in) and `player`, which runs `fake-player.py`, a small MPRIS player with a title, a position and a test tone, on *that* bus. The tone goes to a null sink, never the
  speakers; `spectrum.py` listens there through `MIZU_SPECTRUM_TARGET` (dev only). Check that
  lyrics, song title and spectrum really run before trusting a number.
- [ ] **Step 3:** In it, with music "playing", switch one thing off at a time: `BarDots`, the lyrics widget, the bar's blur region.
- [ ] **Step 4:** Write the table and one sentence naming the largest cost. If the cause is outside the bar and the widgets, stop and report.

### Task 2: `Glass` and `GlassPane`

**Files:**
- Create: `SHELL/modules/common/glass/{Glass.qml,GlassPane.qml,glass.frag,glass.frag.qsb,glass.frag.sha256}`, `scripts/dev/build-shaders.sh`
- Test: `tests/test_mizu_glass.py`, `tests/js/glass-math/test.js`; create `SHELL/modules/common/glass/GlassMath.js`

**Interfaces:**
- Produces: singleton `Glass` with colours `tint`, `tintDeep`, `fill`, `fillHover`, `rim`, `ink`, `inkSoft`, `on`, `blue`, `amber`, `red`; reals
  `radiusCard` 38, `radiusPanel` 40, `power` 2.6; ints `openMs` 520, `closeMs` 240, `fadeMs` 220; real `overshoot` 0.87; bool `reduced`.
- Produces: `GlassPane { property bool deep; property real radius; property bool continuous; default content; readonly property Item blurItem }`.
- Produces: `GlassMath.snap(value, dpr) -> real` and `GlassMath.snapUp(value, dpr) -> real` (whole device pixels).
- Start from the prototype `~/.local/state/agent-artifacts/dotfiles/2026-12/design-v2/rim-spike/glass.frag`.

- [ ] **Step 1: Failing tests**

```js
assert.equal(M.snap(262.4, 1), 262); assert.equal(M.snapUp(262.4, 1), 263)
assert.equal(M.snapUp(100.1, 1.25), 100.8); assert.equal(M.snapUp(0, 1.25), 0)
```
```python
def test_pane_has_no_second_border(self):
    src = read("modules/common/glass/GlassPane.qml")
    self.assertNotIn("border.width", src); self.assertNotIn("border {", src)
def test_shader_is_baked_from_this_source(self):
    self.assertEqual(sha256(GLASS / "glass.frag"), (GLASS / "glass.frag.sha256").read_text().split()[0])
def test_no_reserved_uniform_names(self):
    self.assertNotRegex(read("modules/common/glass/glass.frag"), r"vec4 (top|bottom|left|right)\b")
```
- [ ] **Step 2:** Run both; expect missing files.
- [ ] **Step 3:** Implement. The shader takes `radius, power, dpr, size, tintA, tintB, rim, rimWidth`; clamps `radius` to half the shorter side;
  returns transparent when a side is 0. Border light is one function of the outward normal: 1.0 at the top, 0.34 at the sides, 0.56 at the bottom.
  `build-shaders.sh` runs `qsb --qt6` and writes the sha256.
- [ ] **Step 4:** Colours: `tint` is `Tokens.barHousing` at alpha 0.56, `tintDeep` the same at 0.74; `blue` `#2060ea`, `amber` `#d97a00`, `red` `#e2302b`;
  the light mode keeps light ink on the same tinted glass. Tests pass.
- [ ] **Step 5:** Commit `feat(glass): add the glass tokens and the one-pass pane`.

### Task 3: `Slot`, values that cannot push

**Files:** Create `SHELL/modules/common/glass/{Slot.qml,SlotText.js}`. Test `tests/js/slot-text/test.js`.

**Interfaces:**
- Produces: `Slot { property string text; property string widest; property int align; property int size; property bool fades }`; its width comes from
  `TextMetrics` of `widest`, never from `text`.
- Produces: `SlotText.rate(bytesPerSecond, decimalComma) -> { value, unit }`, at most 4 characters in `value`; units `KB/s`, `MB/s`, `GB/s` only.

- [ ] **Step 1: Failing test**

```js
assert.deepEqual(S.rate(0, true), { value: "0", unit: "KB/s" })
assert.deepEqual(S.rate(9 * 1024, true), { value: "9", unit: "KB/s" })
assert.deepEqual(S.rate(999.7 * 1024, true), { value: "1,0", unit: "MB/s" })
assert.deepEqual(S.rate(12.24 * 1048576, true), { value: "12,2", unit: "MB/s" })
assert.deepEqual(S.rate(250 * 1048576, true), { value: "250", unit: "MB/s" })
for (const b of samples) assert.ok(S.rate(b, true).value.length <= 4)
```
- [ ] **Step 2:** Run, fail. **Step 3:** Implement; tabular digits through `font.features: { "tnum": 1 }`; a change of `text` cross-fades over
  `Glass.fadeMs` only when `fades` is set (titles, not numbers). **Step 4:** Pass. **Step 5:** Commit `feat(glass): add fixed-width slots`.

### Task 4: `GrowPanel`, a panel that grows out of what was pressed

**Files:** Create `SHELL/modules/common/glass/{GrowPanel.qml,GrowMath.js}`. Test `tests/js/grow-math/test.js`.

**Interfaces:**
- Produces: `GrowPanel { function openFrom(item, targetRect); function close(); property Component body; readonly property bool shown; readonly property rect
  now; signal closed() }`, on a `GlassPane` with `deep: true`.
- Produces: `GrowMath.beside(tile, panelW, panelH, area, gap) -> rect` (left of the phone, level with the tile, inside `area`) and
  `GrowMath.below(bar, panelH, area) -> rect` (same x and width as `bar`).

- [ ] **Step 1: Failing test**

```js
const area = { x: 0, y: 60, width: 1920, height: 984 }
assert.deepEqual(G.beside({ x: 1488, y: 804, width: 78, height: 78 }, 356, 300, area, 1424), { x: 1068, y: 693, width: 356, height: 300 })
assert.equal(G.beside({ x: 1488, y: 1000, width: 78, height: 78 }, 356, 300, area, 1424).y, 744)   // kept inside
assert.equal(G.below({ x: 745, y: 10, width: 430, height: 42 }, 270, area).width, 430)
```
  Here `gap` is the x the panel's right edge must not pass.
- [ ] **Step 2:** Run, fail. **Step 3:** Implement. One `NumberAnimation` drives a progress; the rect is mixed from the rect *at the moment of the
  call* to the target, so an interrupted panel continues from where it is. The body has its final size from the start and is clipped, and
  fades in after 90 ms. With `Glass.reduced` the rect jumps and only the fade runs.
- [ ] **Step 4:** Pass. **Step 5:** Commit `feat(glass): add the panel that grows from its button`.

### Task 5: Prove the blur edge in niri

**Files:** Modify the `layer-rule` for `mizu-*` surfaces in `niri/.config/niri/config.kdl` *and* in `scripts/dev/nested-niri.kdl` (the nested session reads only
the second; a test compares the two blocks). Create `scripts/dev/check-edges.py`. Test `tests/test_check_edges.py`.

**Interfaces:** Produces the decision "inset region" or "surface per island" for tracks A to D, written at the top of `GlassPane.qml`.

- [ ] **Step 1: Failing test.** `check-edges.py <with.png> <without.png> <x> <y> <w> <h> <radius>` exits 1 when a pixel more than 0.5 px outside the
  contour differs by more than 4 levels, *or* when the inside is not blurred (local contrast there must fall to a quarter or less): without blur the edge
  test would pass for nothing. Test with three drawn pictures: clean, one stray pixel, not blurred.
- [ ] **Step 2:** Implement and pass.
- [ ] **Step 3:** In the nested session show a pane with `BackgroundEffect.blurRegion` = one `Region` inset by 1 px with `radius` set, over a busy
  wallpaper, at scale 1 and 1.25. Take shots with and without the pane. Run the check for each kind of
  surface the tracks use: the bar (Top), the phone's panel (Overlay) and a widget (Background). If a widget's blur does not work, track C draws a cached
  blurred copy of the wallpaper instead; write that down.
- [ ] **Step 4:** If it fails, try `geometry-corner-radius` with `background-effect` on a surface of exactly the pane's size. Record which one passed. If
  neither does, stop and report: the look needs a decision.
- [ ] **Step 5:** Compare `xray true` with `xray false` for CPU and look, with the wallpaper still and moving; keep the cheaper one that looks right.
  Commit `feat(niri): blur glass panes without stepped edges`.

### Task 6: Controls and the guard

**Files:** Create `SHELL/modules/common/glass/{GlassToggle.qml,GlassSlider.qml,GlassRow.qml}`. Modify `SHELL/services/SettingsService.qml`
(`motion.reduced` false, `control.tiles` [], one-time move of `control.pinned` into it), `SHELL/modules/mizu/oneplus/OneLook.qml`, `SHELL/modules/mizu/settings/SettingsLook.qml` (aliases).
Test `tests/test_mizu_glass_rules.py`.

**Interfaces:**
- `GlassToggle { property string icon; property string label; property bool on; property color tone; property bool expandable; signal tapped(); signal held() }`
- `GlassSlider { property bool vertical; property string icon; property color tone; property real value; signal moved(real percent); signal held() }`
- `GlassRow { property string icon; property string title; property string detail; property string kind /* choice | switch | action */; property bool on; signal tapped() }`

- [ ] **Step 1: Failing test: the guard.** A list `V3_FILES` starts with `modules/common/glass`. For each file in it: no `border.width`, no
  `Easing.OutBack` with an overshoot other than `Glass.overshoot`, no `Behavior on (width|height|implicitWidth|implicitHeight)`. Each track adds its
  finished files to the list.
- [ ] **Step 2:** Implement the three controls: press scale 0.93 in 120 ms, a hold after 380 ms or a right click emits `held` and never also `tapped`,
  keyboard: Space taps, Shift+Space holds, arrows move a slider by 5.
- [ ] **Step 3:** A gallery page under `scripts/dev/gallery/shell.qml` shows every part in its states. Take a shot, compare with mockup v3 by eye.
- [ ] **Step 4:** Run `tests/run-all.sh`. Commit `feat(glass): add the controls and the rules test`.

### Task 7: Put the tracks together (runs last)

**Files:** `SHELL/shell.qml`, `SHELL/services/SettingsService.qml`, `README.md`, `docs/USAGE.md`.

- [ ] **Step 1:** Merge the finished track branches into `feat/design-v3` one at a time, B, A, C, D; run `tests/run-all.sh` after each. Add the lines for
  `shell.qml` that the reports hand over.
- [ ] **Step 2:** Check "Must hold before v3 replaces the current look" from the spec, line by line, with the numbers next to the baseline.
- [ ] **Step 3:** Let the owner try it with `scripts/dev/try-shell.sh`, which brings the current shell back afterwards. `glass` is the default only here.
- [ ] **Step 4:** After the owner accepts: delete the old bar styles, their popups, `BarDots` and unused parts in one commit; update the pictures and the guide.
