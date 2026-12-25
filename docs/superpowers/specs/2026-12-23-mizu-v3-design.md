# Mizu v3: one glass for the whole shell - design

Status: direction (mockup v3) approved 2026-12-23. Follows `2026-12-22-oneplus-phone-design.md`, whose phone body, gestures and 3D rules stay.
Mockup, throwaway and local: `mizu-design-v3.html` in the agent artifacts of 2026-12 (`design-v3/`).

## Why

The owner tried the OnePlus version and found it not beautiful, and not coherent. The shell speaks three visual languages at once: outlined
stickers (bar popups, widgets), glass (the phone) and a third set of tokens (Settings). Its quick toggles are not the ones they use, thin borders
look pixelated, and boxes change size by themselves, which is tiring to look at.

Success: every surface looks like one system, nothing moves unless the owner moved it, and the controls are the ones they reach for.

## Decided with the user

- ColorOS 17 glass with a macOS-like finish: minimal, semi-transparent, blurred, round. Exactly the look of mockup v3.
- **A box never changes size because its data changed.** Size changes only follow an action of the user, with a soft spring.
- Thin borders must be continuous: no steps, no breaks at the corners.
- Popups are redesigned from scratch; the old ones are not a reference.
- Toggles are the ones really used, and a long press or a right click opens more.
- Panels may float beside the phone. The phone can show the owner's real OnePlus 13, with real input.
- Live2D: missing skins, faster and grounded interactions. A click during an animation switches at once. Spine comes later.
- The scope is every surface of the shell. Work runs in parallel where it can.

## Goals, non-goals, anti-goals

- Goals: the rules below hold on every surface; the shell costs less CPU than today; each track can be tried on its own.
- Non-goals: the P3R rice, wallpaper depth, the Spine runtime, vertical bars in the new style, screen recording from the shell.
- Anti-goals: glass that makes the desktop slower; a pretty panel whose buttons do nothing; a fourth visual language.

## What was measured (2026-12-23)

- **Borders.** Three faults on top of each other in `Status_Bar.qml` `FluidIsland`: the blur region is made of whole pixels and sticks out past the
  rounded edge; the bright top line is a separate 1 px rectangle that stops where the curve starts; the width is fractional (it follows text), so the
  right edge falls between pixels. Reproduced in real Qt. A single distance-field shader fixed the last two; its blur edge has not been tried in niri.
- **Resizing.** The right island went from about 470 px to 397 px between two of the owner's screenshots, because "7.9 MB/s" became "9 KB/s".
- **CPU.** `qs` used about 50 % of a core and niri about 40 %, with music playing and a game running. Cause not isolated yet.
- **Live2D clicks**, read from the code, not timed yet: only idle motions are preloaded, so the first click on each zone loads and parses a file;
  a click fires 100 ms after the press; clicks during a motion or its voice are dropped; hit tests use bounding boxes.
- **Live2D display:** `setOpacityFromMotion` is off in the vendored library, so part-opacity curves are skipped. 1218 of 7828 local motions have such
  curves and 354 hold a value other than 1.
- **Skins:** the game installed in Waydroid has 11 Live2D skins missing locally: 8 are on the CDN, 3 (`aerbien_5`, `kongxiang_2`, `nuomandi_2`) only
  in the game. Another 26 are `_hx` variants of skins already present. About 239 others are Spine. The old mirror (MilkyLan) is gone.
- **Real phone:** the only ADB device is Waydroid. scrcpy is not installed.

## The rules (every track)

1. **One surface.** Every panel is a `GlassPane`: fill, corner and border computed in one shader pass, on whole device pixels. No `border.width`
   on glass, no extra highlight lines, no hard offset shadows.
2. **Still boxes.** Text that changes by itself lives in a slot sized for its widest value, with tabular digits. Long text fades out at the slot's
   edge. New content cross-fades inside the box.
   One exception, the owner's choice after living with it (2026-12-23): the bar's centre island fits the song or the notification it shows. It
   is measured when one of these arrives, never when a number in it changes, moves with the same spring, and keeps clear of its neighbours.
3. **Motion has a cause.** Geometry animates only after a click, key, hover, drag or a setting change. It grows out of the thing that was
   pressed and returns into it. Opening: 520 ms, `OutBack` with overshoot 0.87 (about 2.8 %). Closing: 240 ms, no overshoot. Neighbours never move.
4. **On is white.** An active control is a white disc with a coloured glyph: blue, amber for light, red for silence. Off is a faint fill with a
   white glyph. Expandable tiles carry a small up-down mark beside the label.
5. **Icons.** Material Symbols Rounded, filled, one optical size per surface (20 px in the bar), state shown by glyph or opacity. No glyph with
   satellite dots at bar size: use plain `bluetooth`, not `bluetooth_connected`.
6. **Light ink on tinted glass**, tinted from the wallpaper (`Tokens`), never neutral grey. Body text keeps a contrast of 4.5:1 on the brightest
   wallpaper part behind it.
7. **Reduced motion** (`motion.reduced`, new setting): geometry jumps, opacity still fades.
8. **Nothing runs unseen.** No timer, frame loop or audio analysis for something that is hidden, covered or locked.

## Surfaces

**Bar.** Three islands of fixed width at the top, 42 px high: left 330 (workspaces, window title), centre 430 (time, date, now playing), right 632
(CPU, RAM, down, up; then Wi-Fi, Bluetooth, sound, battery; then the bell with its count). Below 1760 logical px they are 280, 360 and 400, and the rates
move into the right panel. A click on an island makes that island grow downwards into its own panel: open windows;
calendar and player; load, network graph and the busiest programs. The status icons show or hide the phone. Only one of them is open, and the
phone steps aside for the right one. A notification takes over the centre island's title slot for 4 seconds; the island does not change. After that
the bell's fixed slot shows the count, "9+" at most; it opens the notifications on the phone.
The tray sits in the left island: five slots, the rest in its panel. The privacy mark has a reserved slot in the right island.
A module switched off in Settings gives its slot back. Weather leaves the bar (it is on the desktop and in the calendar panel).

**Phone control centre.** Header with edit, settings and power; Wi-Fi and Bluetooth; brightness and volume; player; twelve tiles:

| Tile | Tap | Hold or right click |
|---|---|---|
| DNS / VPN | last used profile on or off | NextDNS, WARP, Tailscale, all off |
| Headphones | next EQ preset | volume, every output and preset |
| Mic | mute | level, input device |
| Displays | extend or laptop only | extend, mirror, external only, brightness of each |
| Game | Game Mode | Game Mode, power profile, keep awake |
| Typing | next language | Vietnamese, English, Japanese |
| Quiet | Do Not Disturb | 1 hour, until morning, when fullscreen |
| Eyes | Night Light | warmth, schedule, dark mode |
| Capture | region | region, window, screen |
| Live2D | on or off | character, lock position, touch points |
| Waydroid | start, or ask before stopping | session, open Azur Lane, stop |
| OnePlus 13 | show the real screen | apps in floating windows, notifications, screen off |

Wallpaper, clipboard and lock leave the grid: they have key binds. The order can be edited; a tile whose program is missing is hidden.

**Side panels.** Holding a tile grows a 356 px panel out of that tile to the left of the phone, level with it, kept inside the screen. The other
tiles stay reachable; holding another one moves the panel there. The same component holds everything that floats beside the phone.

**Desktop widgets.** Clock (no box); weather with the next six hours; Today (the next calendar event, then open tasks, checkable); lyrics without a
box, on a wash that fades into the wallpaper: three lines in fixed slots, the current one filled word by word. The other widgets keep their
function and get the glass.

**The rest.** Launcher, notifications on the phone, volume and brightness display, lock screen, Settings, password prompt, tray menus and the login
theme take the same pane, controls and motion. Their functions do not change.

**Real phone.** Mirroring in the phone's display, and phone apps in windows beside it, through scrcpy. A spike decides how the picture gets in.

**Live2D.** Web engine first: preload, no dropped clicks, exact hit test, opacity curves, the 11 skins. Then a time-boxed look at the parked C++
renderer. Everything is driven by the game's own `drags[]` data, as before.

## Approaches

1. **One shared set of glass parts first, then the surfaces in parallel (chosen).** One serial step at the start; after it the tracks touch
   different files and cannot drift apart.
2. Restyle each surface in place, all at once. Starts faster, but that is how three languages appeared.
3. A new shell beside this one. Cleanest, but throws away tested services, IPC and settings.

For the bar: **one window with three islands (chosen)** over a window per island. One region update per frame is cheaper than resizing a layer surface.
For blur edges: **a blur region 1 px inside the border, with `Region.radius` (chosen, to be proven first)**. If steps still show, niri rounds the
surface itself (`geometry-corner-radius`) and each island gets its own window.

## Parts and ownership

New parts live in `modules/common/glass/`: `Glass` (tokens), `GlassPane`, `GlassToggle`, `GlassSlider`, `GlassRow`, `GrowPanel`, `Slot`.
`OneLook`, `SettingsLook` and the glass colours in widgets become aliases of `Glass`, then go.

| Track | Owns | Needs |
|---|---|---|
| 0 Foundation | `modules/common/glass/`, `Theme*`, `Tokens`, shaders, niri layer rules, `SettingsService` keys | - |
| A Phone | `modules/mizu/oneplus/`, `quickPanel/`, `services/Quick*`, new toggle services | 0 |
| B Bar | `modules/mizu/bar/`, `mediaControls/`, `services/Bar*`, `ResourceSource`, `StatusIconsService` | 0 |
| C Desktop | `modules/mizu/desktopWidgets/`, `services/{Clock,Todo,WeatherCard,CalendarCard,Lyrics}*` | 0 |
| D Rest | `launcher/`, `lock/`, `onScreenDisplay/`, `notificationPopup/`, `polkit/`, `settings/`, the SDDM theme | 0 |
| E Live2D | the `mizu-l2d` repository | - |
| F Real phone | `spikes/phone-link/`, later `services/PhoneLinkService.qml` | a phone on USB |

`shell.qml` belongs to track 0. Another track hands its line over in its report. The old bar styles and popups stay selectable until the owner has
accepted the new ones, then one commit removes them.

## Constraints

- Work happens in `.claude/worktrees/design-v3` and worktrees cut from it. `quickpanel-split` is bound into the running session: saving QML there
  changes the live desktop.
- Test sessions run off-screen on the Intel GPU (`scripts/dev/nested-shell.sh`), never while a game is running.
- Local commits only, on `feat/design-v3*`. No push, no merge to `main`.
- `sudo` lines are handed to the owner. Plasma's files stay byte-identical. Noctalia's off-limits list holds.
- Qt 6.12.1: never give an interactive item to a 3D texture; never hide and re-show a window with a `View3D`; no `Behavior` on a singleton's property;
  no `ShaderEffect` property called `top`, `bottom` or another reserved name; `ShaderEffect` receives colours with alpha already multiplied in.
- Game assets, models and dumps never enter git.
- No test types the owner's password or a wrong one against the real account: `pam_faillock` would lock it, `sudo` included.
- `~/Projects/Tools/mizu-l2d` is what the wallpaper runs from: its branch is never switched; Live2D work has a worktree of its own.
- Stopping Waydroid or another program always asks first: it can end a running game.

## Must hold before v3 replaces the current look

- An 8x zoom of every pane's corners: no pixel outside the border differs from the wallpaper by more than 4 of 255 levels.
- Over 60 s of changing data, titles and notifications, no island, tile or widget changes its x, y, width or height.
- Median 60 fps while a panel grows on the Intel GPU at 1080p, no frame above 33 ms after the first opening.
- CPU, no game, music playing, nothing open: `qs` at most 8 % of a core. Idle and silent: at most 2 %. Memory no higher than before.
- Live2D: 50 ms or less from the event that fires (press or release, see below) to the first changed frame, warm or cold, on both monitors.
- Dark and light, both monitors, checked by the owner's eye.

## Our calls, to correct if wrong

- A plain click zone fires on the press, without today's 100 ms wait. Only a zone that can also be dragged or held waits for the release. This leaves the
  game's timing for a faster feel.
- Weather leaves the bar; the tray moves to the left island. The battery's percentage and the keyboard language leave the bar too: they are in the right
  panel and on the Typing tile. The right island is wider than in the mockup, to hold the bell and the privacy mark.
- Toggles pinned from Settings (`control.pinned`) become tiles.
- "Headphones" steps through the EQ presets of the device in use, not through every output.
- New bar style name: `glass`. It is horizontal only; a vertical bar keeps the old style.
- The CPU and frame budgets above.
