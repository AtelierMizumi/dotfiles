# Mizu v3, track C: Desktop widgets and lyrics - Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Clock, weather, Today and lyrics as in mockup v3, and the other widgets in the same glass.

**Architecture:** The existing widget windows keep their placement, copies per monitor, edit mode and focus rules. Only what they draw is replaced, by small
face files. Choosing what to show is pure JavaScript.

**Tech Stack:** Track 0's parts, `WeatherSource`, `TodoService`, `CalendarCardService`, `LyricsService`.

**Spec:** `docs/superpowers/specs/2026-12-23-mizu-v3-design.md` (read "The rules" and "Constraints" first)

**Needs:** track 0. **Branch:** `feat/design-v3-desktop`.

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

- No calendar events and no tasks, or 30 tasks: the card keeps its size and says what to do (Task 2).
- A lyric line longer than the widget, and Japanese text without spaces (Task 3).
- Lyrics with line times only: no fake word timing, the line lights as a whole (Task 3).
- No network for weather, or data from yesterday: the old values with their age, not a blank (Task 1).
- A Live2D wallpaper behind the cards: tint only, no blur, and the text stays readable (Task 1).
- Saved positions of the old, larger cards: still on the screen after the change (Task 1).

---

### Task 1: Clock and weather faces

**Files:** Create `SHELL/modules/mizu/desktopWidgets/faces/{ClockFace,WeatherFace}.qml`, `WeatherRows.js`. Modify `ClockWidget.qml`, `WeatherCardWidget.qml`,
`WidgetGlassCard.qml` (now a `GlassPane`). Test `tests/js/weather-rows/test.js`.

**Interfaces:** `WeatherRows.next(hourly, now, count) -> [{ hour, icon, temp }]`; `WeatherRows.advice(hourly, now, language) -> string` (first hour with rain
in the next 12, else "").

- [ ] **Step 1: Failing test:** six hours from the next full hour, across midnight; advice "Mưa từ 15 giờ" and "" ; fewer than six hours left.
- [ ] **Step 2:** Nothing in the clock redraws between two minutes (the old one draws 10 times a second). `ClockFace` 188 px, weight 220, the ones of the hour red, no box. `WeatherFace` 392 x 176. A click opens the day panel's weather line.
- [ ] **Step 3:** A saved position is clamped to the screen with the new size. **Step 4:** Shots over a bright and a dark wallpaper; measure text contrast,
  at least 4.5:1. Commit `feat(widgets): new clock and weather`.

### Task 2: Today

**Files:** Create `faces/TodayFace.qml`, `TodayRows.js`. Modify `TodoWidget.qml`. Test `tests/js/today-rows/test.js`.

**Interfaces:** `TodayRows.rows(events, tasks, now, limit) -> [{ kind: "event" | "task", title, time, index }]`: the next event of today first, then open
tasks in their order.

- [ ] **Step 1: Failing test:** an event that has ended is skipped, one going on now is kept; limit 3; `index` points into the task list; both empty gives `[]`.
- [ ] **Step 2:** The card is 392 x 196 with three rows. A checked task stays 1.5 s, then the rows cross-fade. A click on the title edits it; "+" appears on hover
  in a reserved place. Empty text: "Hôm nay trống. Bấm + để thêm việc."
- [ ] **Step 3:** Commit `feat(widgets): add Today`.

### Task 3: Lyrics

**Files:** Create `faces/{LyricsFace,LyricRow,Wash}.qml`, `LyricsRows.js`. Modify `LyricsWidget.qml`. Delete `LyricsLine.qml` and `LyricsWord.qml` when unused.
Test `tests/js/lyrics-rows/test.js`.

**Interfaces:** `LyricsRows.at(lines, ms) -> { previous, current, next, word, progress }`; `LyricsRows.gap(lines, ms) -> bool` for an instrumental part.

- [ ] **Step 1: Failing test:** before the first line, between lines, the last line, overlapping lines (the later one is current), lines without words (`word` is -1).
- [ ] **Step 2:** The widget is 860 x 232 with three 60 px slots. A new line moves the rows by a transform over 700 ms. Song changes cross-fade. A line that is too
  long shrinks to 0.8 once, then fades at the edge.
- [ ] **Step 3:** The word fill is one `NumberAnimation` per word, started at the word's time. No `FrameAnimation`; nothing animates between words, when
  paused, covered or locked.
- [ ] **Step 4:** `Wash`: over a still picture, a blurred copy of that part of the wallpaper with a radial mask, rendered once and cached; over Live2D, only the
  tinted gradient. **Step 5:** Right click: earlier or later by 250 ms, source, hide. **Step 6:** Measure with the fake player of track 0, Task 1: the widget adds at most 3 % of
  a core. Commit `feat(lyrics): calm lyrics without a box`.

### Task 4: The others

- [ ] **Step 1:** Calendar, profile and sticky notes: remove outlines, offset shadows and tilted plates, use `GlassPane` and `Glass` colours. No change of function.
- [ ] **Step 2:** Default placement from mockup v3 for a new screen; existing placements stay. **Step 3:** Add the files to `V3_FILES`, measure idle: at most
  2 % for the whole shell. Commit `feat(widgets): move the remaining widgets to glass`.
