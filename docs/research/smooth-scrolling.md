# Smooth & Inertial Scrolling on niri (mouse wheel + touchpad)

Goal: macOS-like scrolling in every app under niri — a mouse wheel that glides with momentum,
and a touchpad that keeps coasting after the fingers lift and stops when they touch down again —
without touching the Plasma session.

Researched 2026-11-29. Follow-up to a first-pass report produced by another agent; section 3
lists what that report got wrong. Link labels are defined at the bottom of the file.

## 0. Source quality

Every claim carries one of these tags:

- **[code]** read in upstream source: `Wayne6530/smooth-scroll-linux` @ `e85a3fa` (2026-11-29),
  niri `v26.04` `src/backend/tty.rs` and `main` `src/input/mod.rs`, Firefox
  `modules/libpref/init/StaticPrefList.yaml` (main), libinput `doc/user/lua-plugins.rst` (main).
- **[host]** checked on this machine.
- **[tracker]** upstream bug tracker / merge request state.
- **[unverified]** plausible, not confirmed. Do not build on these without testing.

## 1. Host facts

- niri `26.04 (8ed0da4)`, libinput `1.32.0` [host].
- Mouse: `Compx VGN Mouse 2.4G Receiver`, `/dev/input/event11`, REL capability mask `0x1943`
  = X, Y, HWHEEL, WHEEL, WHEEL_HI_RES, HWHEEL_HI_RES [host]. The kernel emits `*_HI_RES` for
  every wheel since 5.0 (120 per notch), so this does not prove a true hi-res wheel.
- Touchpad: `SYNA7DB5:01 06CB:CD41` (Synaptics I2C) [host].
- `niri/.config/niri/config.kdl`: touchpad `tap` + `natural-scroll`; mouse `accel-profile "flat"`;
  `Mod+WheelScroll{Up,Down}` binds with `cooldown-ms=150` [host].
- The niri binary links `libinput_plugin_system_load_plugins` [host], and the `v26.04` source
  appends `$XDG_CONFIG_HOME/libinput/plugins` before the system paths [code].
  Neither `/etc/libinput/plugins` nor `/usr/share/libinput/plugins` exists yet [host].

## 2. Where scrolling physics lives on each platform

**macOS.** The OS owns the physics. Trackpad events carry `phase` (fingers down) and
`momentumPhase` (OS-generated coast after lift), so every AppKit/WebKit/Electron view gets the
same curve. A plain wheel mouse does *not* get momentum on stock macOS; Mos and Mac Mouse Fix
intercept `CGEvent` wheel events and re-emit continuous pixel deltas with their own inertia.
Exact constants quoted in the first-pass report (e.g. a `0.998`/ms deceleration rate, which is
`UIScrollView.DecelerationRate.normal` on iOS) are [unverified] for `NSScrollView`.

**Linux/Wayland.** Physics is split over three layers, and each app picks its own curve:

| Layer | Wheel | Touchpad |
|---|---|---|
| Kernel / evdev | `REL_WHEEL` (notches) + `REL_WHEEL_HI_RES` (1/120 units) | raw MT contacts |
| libinput | passes wheel through; no animation | turns 2-finger motion into continuous `finger` axis events, ends with a zero-length stop; **never** generates momentum — by design, it leaves that to toolkits [tracker] |
| Compositor (niri) | forwards `wl_pointer.axis_value120` | forwards axis, `axis_source=finger`, `axis_stop`, and hold gestures [code] |
| Toolkit / app | may animate each notch (Firefox, Chromium) or jump | 1:1 while fingers move; kinetic coast starts on `axis_stop`, cancels on a hold gesture |

So "smooth everywhere" is two separate problems:

1. **Wheel**: something must turn notches into a stream of small hi-res deltas *with inertia*.
   Only a layer below the apps can do that uniformly (section 4).
2. **Touchpad**: the stream is already continuous; only the *coast after lift* differs per toolkit.
   That cannot be fixed globally without double-coasting in apps that already do it (section 5).

## 3. Corrections to the first-pass report

| First-pass claim | Status |
|---|---|
| Set `apz.gtk.kinetic_scroll.enabled = false` in Zen | **Wrong for this goal.** That pref (default `true` on GTK) is Firefox's own *touchpad* kinetic scrolling [code]. The wheel daemon never touches the touchpad (no touchpad path in its `src/`) [code], so there is nothing to de-duplicate. Turning it off removes touchpad inertia. Keep it on. |
| Firefox compresses wheel animation to 50 ms on fast repeats | Partly right: `general.smoothScroll.mouseWheel.durationMinMS = 50`, `durationMaxMS = 200` (not 150) [code]. Each repeat retargets a short Bézier, so fast flicks end abruptly instead of coasting. `general.smoothScroll.msdPhysics.enabled` is on only in Nightly [code]. |
| Chromium compresses to 100 ms (`kInverseDelta`) | [unverified] — not checked in Chromium source. |
| GTK4 / Qt6 "jump per notch" | Only true for discrete input. GTK4 consumes `axis_value120` [tracker], so with a daemon feeding hi-res deltas it scrolls continuously. "Doesn't animate a notch" ≠ "can't take hi-res input". |
| "Discord Phoenix uses GPUI" | No source found. Dropped. |
| `damping = 3.1`, `min_deceleration = 1420`, Hybrid mode, 500 Hz | These are just the shipped defaults in `config/smooth-scroll.toml` [code], not values tuned for this machine. 500 Hz = `tick_interval_microseconds = 2000`. |
| `keyboard_passthrough_keys = [29, 97, 125, 126]` | Correct default: Ctrl and Super held → wheel passes through raw; press/release also brakes [code]. Matters for `Mod+WheelScroll` binds and Ctrl+wheel zoom. |
| `smooth-scroll-linux-git` exists in the AUR | Correct. 86 stars, MIT, pushed 2026-11-29; AUR package has 0 votes [code][tracker]. |

## 4. Mouse wheel: options

### Option A — `smooth-scroll-linux` (evdev grab → uinput)

How it works [code]: grabs the physical mouse with `EVIOCGRAB`, drops native `REL_WHEEL_HI_RES`,
feeds `REL_WHEEL` notches into a smoother, and emits `REL_WHEEL_HI_RES` every tick from a uinput
virtual mouse that also replays motion and buttons.

Physics [code]:
- Speed model: speed from event intervals (`speed_factor / interval`, clamped per step), decays
  `v·exp(−damping·t)` with deceleration clamped to `[min_deceleration, max_deceleration]` —
  exponential at high speed, linear tail at low speed (close to the feel of iOS/macOS momentum).
- Distance model: each notch adds `wheel_tick_distance` (120 = one native notch) to a budget,
  released along the same decel curve. Hybrid = max of the two, so slow single notches still move
  one notch and fast flicks accelerate.
- Brakes: click, reverse wheel (first reverse notch is eaten), mouse movement > 30 units in 20 ms,
  Shift (brake), Ctrl/Super (passthrough).
- Extras: Free Spin (hold right button), Drag View (middle button, only while scrolling), Auto
  Scroll (off), Scroll Lock = direct-mode toggle.

Known limits [code]:
- It cannot see app scroll position: at a page edge the inertia keeps emitting, and the first
  reverse notch only brakes.
- Apps on a whole-notch input path get jumpy or drop the first notch. Per-app passthrough exists
  **only** through the GNOME and KDE extensions. On niri, games, Waydroid and XWayland apps get
  inertia too (bad for weapon-switching while `p5r-launch` runs).
- 2.4 GHz receivers with jittery timing can make Speed mode accelerate unexpectedly; the FAQ then
  recommends Distance mode.
- The libinput "dead zone at scroll start" bug for virtual devices (#1129) was fixed by MR 1213,
  merged 2025-06-09 [tracker]; libinput 1.32 here includes it.

Fit with this repo:
- It is a **root system service** (`/usr/lib/systemd/system/smooth-scroll.service`,
  `WantedBy=graphical.target`) that grabs the mouse in **every** session, so it also changes
  Plasma. That conflicts with the "Plasma stays untouched" rule unless the service is started and
  stopped from the niri session (needs a polkit rule or a sudoers line, i.e. a `sudo` step).
- niri gap closable by a small bridge: `niri msg --json event-stream` → on focus change, map
  `app_id` → `ss-profile 1` (passthrough) or `ss-profile 0`. The CLI extension provides
  `ss-profile`/`ss-status` over the `/dev/shm/smooth_scroll_shm` IPC [code].
- PKGBUILD [code]: `cmake -B build` without `-DCMAKE_BUILD_TYPE=Release` (so `--config Release`
  is a no-op on Makefiles: unoptimised build), and CMake `FetchContent` downloads tomlplusplus
  during `build()`. Patch the PKGBUILD or build by hand.

### Option B — libinput Lua plugin loaded by niri (experimental)

The libinput plugin API v1 [code] has every piece a wheel smoother needs:

- `device:connect("evdev-frame", …)` sees raw frames before libinput; returning a modified frame
  drops `REL_WHEEL` / `REL_WHEEL_HI_RES`.
- `libinput:timer_set_relative(µs)` + `"timer-expired"` give a tick loop;
  `device:append_frame({ {usage = evdev.REL_WHEEL_HI_RES, value = n} })` is allowed from the timer.
- `device:disable_feature("wheel-debouncing")` stops libinput from delaying small hi-res deltas.
- One script sees all devices, so it can also watch keyboard frames for Ctrl/Super/Shift brakes.

Why it is attractive here:
- niri adds `~/.config/libinput/plugins/` [code]: user-level, stowable from this repo, no root,
  no uinput, no device grab, and Plasma never loads it (KWin does not add that path [unverified]).
- Runs on libinput's own timeline, so no extra process and no forwarding latency.

Risks and unknowns [unverified until tested]:
- Runs inside the compositor process: a slow or buggy script affects all input.
- One timer per plugin; ticks may be coalesced by niri's event loop dispatch.
- No access to the focused window (sandboxed), so no per-app passthrough. A keyboard toggle is the
  only escape hatch.
- Whether niri forwards plugin log messages to its journal.
- Plugins load once at libinput init → every change needs a niri restart.

First gate before investing: a no-op plugin that only calls `libinput:register({1})` and
`libinput:log_info("loaded")`, then restart niri and look for the line in
`journalctl --user -b | grep -i libinput`.

### Option C — per-app settings only

Leave wheel input alone and tune each app (Firefox `general.smoothScroll.*`, Chromium smooth
scrolling). Never gives momentum outside browsers; listed only as the baseline.

## 5. Touchpad

Inertia belongs to the toolkit; niri already forwards everything the toolkits need: `finger`
source, `axis_stop`, and pointer hold gestures (`on_gesture_hold_begin` → `gesture_hold_begin`) [code].

| Toolkit / app | Coast after lift | Stops on 2-finger touch |
|---|---|---|
| GTK4 | yes (`axis_stop` + finger source) [tracker] | yes, hold gesture [tracker] |
| GTK3 | yes [tracker] | needs finger movement (libinput #300) [tracker] |
| Firefox / Zen | yes, `apz.gtk.kinetic_scroll.enabled = true` [code] | yes, fixed 2024-10 (bug 1568722) [tracker] |
| Qt Quick / Kirigami (KDE QML apps, Quickshell?) | yes for touchpad since mid-2025 [tracker]; Quickshell [unverified] | [unverified] |
| Qt Widgets (Dolphin, Okular) | mostly no (QScroller is opt-in per app) [tracker] | — |
| Chromium / Electron (VS Code, Discord) | [unverified] on Wayland | [unverified] |
| Zed (GPUI) | [unverified] | [unverified] |
| Terminals (foot, kitty, Alacritty) | [unverified]; usually no | — |

Do **not** add a global touchpad momentum layer: GTK and Firefox would coast twice.
What can be tuned globally is speed: niri's touchpad/mouse `scroll-factor` and the touchpad accel
profile. Check `scroll-factor` in the niri 26.04 wiki before using it.

### 5.1 This touchpad: what it reports and what can be tuned

Measured 2026-11-29 [host]:

- `SYNA7DB5:01 06CB:CD41`, I2C HID v1.00 on `i2c_designware.1`, driver `hid-multitouch`
  (a Windows Precision Touchpad). Clickpad (`INPUT_PROP_BUTTONPAD`), 5 slots.
- 0–1236 × 0–896 at 12 units/mm = 103 × 74.7 mm, matching udev `ID_INPUT_WIDTH_MM/HEIGHT_MM`,
  so libinput's acceleration is already normalised to the right physical size.
- `fuzz = 0`; **no `ABS_MT_PRESSURE` and no `ABS_MT_TOUCH_MAJOR`**, but `ABS_MT_TOOL_TYPE` up to
  `MT_TOOL_PALM` — the firmware flags palms itself and libinput honours that.
- No entry in `/usr/share/libinput/*.quirks` for this device or for the Nitro AN515-58.
  No known Linux issue for this exact ID turned up.

Consequences:

- libinput's pressure/size-based thumb and palm detection can never run here. Palm handling is
  firmware palm flag + edge zones + disable-while-typing.
- niri passes `false` for `dwt`/`dwtp` when the lines are missing [code], so DWT was **off**.
  Now enabled in `config.kdl` (`tests/test_niri_touchpad.sh`). DWT pairs only with *internal*
  keyboards; typing on the external Sofle does not pause the touchpad.
- niri 26.04 only exposes `adaptive` and `flat` accel profiles [code]; libinput's `custom` curve
  is not reachable from niri config.
- Two-finger scroll speed: `scroll-factor` in the `touchpad` block (niri multiplies finger-source
  axis events by it [code]). Coast after lift stays app-side (section 5).

Next tuning is data-driven: `scripts/touchpad-probe` waits for a first touch, then walks through
four timed steps (still finger, slow circles, palm, two-finger scroll) with a 3-2-1 countdown and a
terminal bell, records each step separately and prints a verdict. `--seconds N` keeps the old free
recording. Still-finger jitter is the per-axis σ (mm) around a 9-frame centred mean, so only the
"still" step gives a clean noise figure.

First free recording (all gestures mixed, 2026-11-29) [host]: 1841 contact frames, **138.9 Hz**,
p95 frame interval 7.3 ms (steady), max 2 fingers, firmware palm flag seen once. Its 0.2 mm
"jitter" mixes in finger motion and is not a noise figure; rerun the guided steps.

Guided run (2026-11-29) [host]:

| Step | Frames | Rate | p95 interval | Result |
|---|---|---|---|---|
| still | 483 | 138.9 Hz | 7.26 ms | jitter **0.0 mm**: firmware holds a resting finger perfectly still |
| move | 559 | 138.9 Hz | 7.27 ms | 0.12 mm residual is circle curvature, not noise |
| palm | 188 | 128.2 Hz | 8.87 ms | firmware flagged 2 palm contacts (`MT_TOOL_PALM`) |
| two_fingers | 474 | 138.9 Hz | 7.28 ms | up to 3 contacts seen (a thumb or palm edge joined) |

Conclusion: the hardware is clean — steady ~139 Hz, no measurable sensor noise, firmware palm
flag works. A smoothing plugin would only add latency, so none is planned. What is left is
preference: `accel-speed`, `scroll-factor` and `click-method` in niri's touchpad block, and
app-side kinetic scrolling (section 5).

| Probe result | Action |
|---|---|
| report rate < ~100 Hz or p95 interval ≫ median | check I2C power management / `i2c_hid` before any tuning |
| still jitter > ~0.1 mm | consider a niri-only Lua plugin smoothing `ABS_MT_POSITION_*` (Plasma-safe) |
| still jitter ≈ 0 | leave libinput's hysteresis as is; tune only `accel-speed` and `scroll-factor` |
| `palm_touches = 0` after a palm test | firmware palm flag is not sent; rely on DWT and edge zones |

## 6. Per-app settings once a wheel smoother runs

- **Zen/Firefox**: A/B test `general.smoothScroll.mouseWheel = false` (daemon input arrives as many
  small hi-res deltas; Firefox ≥ 133 takes `axis_value120` [tracker], and its own 50–200 ms
  animation on top may lag). Keep `apz.gtk.kinetic_scroll.enabled = true`.
- **Chromium/Electron**: A/B test `--disable-smooth-scrolling` (or `chrome://flags/#smooth-scrolling`).
- Everything else: leave at defaults.

## 7. Test plan on this machine

1. Measure wheel timing jitter: `sudo evtest /dev/input/event11`, flick the wheel, look at the
   timestamp spread. Large jitter → start with Distance mode, not Hybrid.
2. For Option B, run the no-op plugin gate (section 4).
3. For each candidate, check: Zen, VS Code (Electron), a GTK4 app, Dolphin, Zed, foot, the Mizu
   Quickshell bar flickables, an XWayland app, Waydroid, a game, and `Mod+WheelScroll` workspace
   switching. Record: smooth? momentum? jumps? first-notch drop? edge-bounce lag?
4. Touchpad pass over the same list using the matrix in section 5 to fill in the [unverified] cells.

## 8. Recommendation

Prototype **Option B** first: it is the only path that is user-level, Plasma-safe and stowable in
this repo, and the plugin API has every piece the physics needs. Port the speed/distance/hybrid
math from `smooth-scroll-linux` (MIT) rather than inventing a curve. If the no-op gate fails or
tick timing is uneven, fall back to **Option A** started from the niri session only, plus the
`niri msg event-stream` → `ss-profile` bridge for games, Waydroid and XWayland.
For the touchpad, change nothing globally; fill the matrix and fix per app.

[ssl-repo]: https://github.com/Wayne6530/smooth-scroll-linux
[ssl-faq]: https://wayne6530.github.io/smooth-scroll-linux/faq.html
[ssl-aur]: https://aur.archlinux.org/packages/smooth-scroll-linux-git
[libinput-lua]: https://wayland.freedesktop.org/libinput/doc/latest/lua-plugins.html
[libinput-1129]: https://gitlab.freedesktop.org/libinput/libinput/-/work_items/1129
[libinput-mr1213]: https://gitlab.freedesktop.org/libinput/libinput/-/merge_requests/1213
[libinput-300]: https://gitlab.freedesktop.org/libinput/libinput/issues/300
[niri]: https://github.com/niri-wm/niri
[ff-prefs]: https://github.com/mozilla-firefox/firefox/blob/main/modules/libpref/init/StaticPrefList.yaml
[ff-1568722]: https://bugzilla.mozilla.org/show_bug.cgi?id=1568722
[ff-1836886]: https://bugzilla.mozilla.org/show_bug.cgi?id=1836886
[gtk-756729]: https://bugzilla.gnome.org/show_bug.cgi?id=756729
[kde-454428]: https://bugs.kde.org/show_bug.cgi?id=454428
[kde-plasma-inertia]: https://blogs.kde.org/2025/06/28/this-week-in-plasma-inertial-scrolling-rdp-clipboard-syncing-and-more-session-restore/
[kde-420925]: https://bugs.kde.org/show_bug.cgi?id=420925
[qscroller]: https://doc.qt.io/qt-6/qscroller.html
