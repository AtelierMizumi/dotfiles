# Mizu v3, track E: Live2D - Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A click changes the picture within 50 ms, always, and the 11 missing skins are there.

**Architecture:** The web engine stays. New pure modules in `web/engine/` do hit testing and preloading; the trigger engine gets a different click policy. All
behaviour still comes from the game's `drags[]` data.

**Tech Stack:** PixiJS 6.5.10, pixi-live2d-display 0.4.0 (vendored), WebKitGTK 6.0, node tests and CDP probes.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Repository:** a new worktree of `~/Projects/Tools/mizu-l2d` at `~/Projects/Tools/mizu-l2d/.claude/worktrees/v3-interaction`, branch `feat/v3-interaction` from
`master`. Never switch the main checkout: the wallpaper runs from it. Setup: link the ignored `web/assets`, `web/data` and `web/vendor/*.js` from the main checkout,
serve on another port than 8787, then `node --test tests/unit/` must pass. **Needs:** nothing; can start with track 0.

## Global Constraints

- Test model `gaoxiong_7`, second `antu_2`; never `aersasi_3`. Run nothing heavy while a game is running.
- No prefab names, mesh numbers or parameter lists in `web/engine/` (AC-5.8). No game file enters git.
- `node --test tests/unit/` and `node tests/probe/run-all.mjs` stay green; a test that states the old click policy is changed on purpose, in the same commit
  as `docs/PARITY-SPEC.md`.
- The game in Waydroid is only read, through `adb`, never stopped or changed. Local commits only.

## Review Focus

- Clicking wildly for 10 s: no stuck pose, no two voices at once (Task 3).
- Changing the character while motions are still loading (Task 4).
- A pose reached through a sequence, such as `antu_2`'s lift: an interrupting click must not skip its state change (Task 3).
- A zone hidden in the current pose, or behind another one: the visible one on top wins (Task 5).
- A click on the mirrored monitor at another resolution (Task 6).

---

### Task 1: Measure

**Files:** Create `tests/probe/p3_latency.mjs`; results to `STATUS.md`.

**Interfaces:** Prints per zone, cold and warm: `down->fire`, `fire->motion start`, `start->first changed parameter`, in ms, and `down->change`; exits 1 when fire to change is above `--max`.

- [ ] **Step 1:** Write it with `cdp.mjs`; real `Input.dispatchMouseEvent` with the button held for 90 ms, as a person does; ten zones, `gaoxiong_7` and `antu_2`. **Step 2:** Run it and write the table. The largest
  part decides the order of Tasks 2 to 5. Commit `test(probe): time a click to its first changed frame`.

### Task 2: Part opacity

**Files:** Modify `web/main.js` (before the first model loads). Create `tests/probe/p3_opacity.mjs`.

- [ ] **Step 1: Failing probe:** find by script a local motion whose `PartOpacity` curve leaves 1, play it, sample the part in the middle; expect the curve's value
  within 0.05. **Step 2:** Set `PIXI.live2d.CubismConfig.setOpacityFromMotion = true`. **Step 3:** Pass. When a motion ends, the parts it changed return to their defaults,
  unless the new pose's own motion sets them: assert it.
- [ ] **Step 4:** Shots before and after of ten affected models for the owner. Commit `fix(engine): apply part opacity curves`.

### Task 3: Clicks that answer

**Files:** Modify `web/engine/triggers.js`, `web/main.js`, `docs/PARITY-SPEC.md` (AC-2.x). Test `tests/unit/engine/triggers.test.mjs`, `tests/probe/p0_busy.mjs`.

**Interfaces:** `createTriggerEngine({ zones, ctx })` gains `ctx.interrupt(zone)`, called before `ctx.fire` when a motion or voice is running.

- [ ] **Step 1: Failing tests:** a zone with only a click (types 2, 6, 9, 11, 15 without `param` or a hold action) fires on `down` at once; a zone that can
  also be dragged or held fires on `up` when it moved less than 30 units in less than 500 ms; a click during a motion calls
  `interrupt` once, then `fire`; the same zone again within 250 ms is ignored; `limitTime` still holds; a long press never also fires a click.
- [ ] **Step 2:** `interrupt` stops the voice and bubble, applies the state change the running action still owed, and starts the new motion with its own fade in.
  Idle chatter never interrupts. **Step 3:** Probe: 100 random clicks in 10 s, then the model returns to idle within one motion's length, with one voice at a time.
- [ ] **Step 4:** Commit `feat(engine): switch at once when clicked during a motion`.

### Task 4: Preload

**Files:** Create `web/engine/preload.js`. Modify `web/main.js`. Test `tests/unit/engine/preload.test.mjs`.

**Interfaces:** `preloadOrder(zones, groups) -> [group]` (actions of zones usable in the current pose, then other zone actions, then the rest);
`createPreloader({ order, load, idle }) -> { start(), promote(group), stop() }`, one load at a time, in idle time.

- [ ] **Step 1: Failing tests:** order; `promote` puts a group next; `stop` during a load drops its result; a failed load is skipped and tried again on demand.
- [ ] **Step 2:** Implement; hovering a zone promotes its group. **Step 3:** Measure memory with all of `baifeng_3` loaded (83 motions, 24 MB): the web process may grow by at
  most 150 MB, else keep only zone actions. **Step 4:** Commit `perf(engine): load motions before they are clicked`.

### Task 5: Exact hits, cheap frames

**Files:** Create `web/engine/hit.js`. Modify `web/main.js` (`findHotspotAtPoint`, `updateHotspots`). Test `tests/unit/engine/hit.test.mjs`.

**Interfaces:** `pointInMesh(x, y, vertices, indices) -> bool`; `pickZone(x, y, candidates, pad) -> zone | null`, highest render order first, then nearest within `pad`.

- [ ] **Step 1: Failing tests:** inside and outside a triangle, the empty corner of a rotated quad's box, two overlapping zones, a miss within and beyond 12 px.
- [ ] **Step 2:** Implement. With the tips off, zones are computed only when the pointer moves, at most once per frame, and never at rest.
- [ ] **Step 3:** `tickMs` at rest and with tips off, before and after, into `STATUS.md`. Commit `perf(engine): hit the real mesh and only when asked`.

### Task 6: The mirrored monitor

- [ ] **Step 1:** In `wall/mizu-l2d-wall.py` forward press, move and release instead of one tap on release; `window.mizu.pointer(type, x, y)` replaces the timed tap.
  **Step 2:** Map through the cover fit, not plain width and height; unit test for 1920x1080 to 2560x1080. **Step 3:** `p3_latency.mjs` through the host: at most
  50 ms on both. Commit `fix(wall): forward the whole press from the mirror`.

### Task 7: The missing skins

- [ ] **Step 1:** Create `scripts/refresh-catalog.py`: fetch `l2d_mapping.json`, check its shape, merge `~/.local/share/mizu/data/l2d_extra.json`, replace the file atomically
  and print what is new. Unit test with two small files. **Step 2:** Run it and download the eight: `lafei`, `biaoqiang`, `lingbo`, `xuefeng`, `mingshi`, `z23`,
  `nabulesi_3`, `moluotuofu_2`; `--verify` each and look at each once.
- [ ] **Step 3:** The other three need an extractor. Ask the owner before downloading AssetStudioMod (name the release, source and size). Copy only those bundles with
  `adb pull`, extract into the usual layout, add them to `l2d_extra.json`. If the bundles are encrypted, stop and report.
- [ ] **Step 4:** Remove the dead MilkyLan source from code and docs. Hand the new mapping to track D for the shell's copy. Commit `feat(catalog): refresh from the source`.

### Task 8: One day for the native renderer

- [ ] **Step 1:** Only after Task 7. Two suspects in `src/model/model_runtime.cpp`: textures are flipped although `docs/PLAN.md` says not to, and the negative `m[5]` in `draw`
  turns the triangles round, which breaks culling and masks. Test each alone with `MIZU_NO_MOTION=1`.
- [ ] **Step 2:** If `gaoxiong_7` matches the web picture, measure memory, CPU and click time against the web host. **Step 3:** Write one page: go on, or leave it, with numbers.
  No port without the owner's yes.
