# The phone becomes a OnePlus 13 running ColorOS - design

Status: approved 2026-12-22. Steps 1, 2 and 5 are done, on the branch `feat/oneplus-phone`: there is only this phone now.
Prototype: `~/.local/state/agent-artifacts/dotfiles/2026-12/oneplus-phone/` (throwaway; `try.sh` drives its gestures).

## Why

The phone is Mizu's centrepiece, but it is SekaiPop's: always tilted, cut off at the bottom, half empty, with small text.
It should look like a real phone, work like Android, and stay out of the way while its owner is working.

## Decided with the user

- The body is a white OnePlus 13, our own model (not a bought one). There is no screen on its back.
- The interface follows ColorOS 17.
- A notification must not cover the work.
- The P3R rice is separate and comes later.

## What it does

- **Opening:** the phone rises at the right edge, turns once, and then stands straight and whole, beside the work.
- **Home:** tall clock with the red 1, weather, the user's apps, a dock and search. Typing searches at once, as today.
- **Pull down on the right:** control centre. **On the left:** notifications. **Up:** home, then away. The sheet follows
  the finger, so a pull can be changed halfway. The same works with a mouse, a touchpad drag and a touch screen.
- **A notification** is one line inside the bar for about 4 seconds, then a count. Windows never sit under the bar, so
  nothing is covered. A click opens the list on the phone.
  - Do Not Disturb, or a fullscreen window: only the count changes.
  - Critical ones stay on the bar until they are read.
- **Music:** one spectrum feeds the control centre's wave and the bar's dot matrix. Only one of them moves strongly.

## Approaches

1. **New phone beside the old one, behind a setting, then retire the old one (chosen).** The shell stays usable at every
   step and one switch goes back. Two phones exist in the code for a while.
2. Change `PhoneBody.qml` in place. Less code, but Settings and Super+P share it and would break together.
3. Rewrite in Rust. Most freedom, but gives up most of a working shell.

## Parts

| Part | Job | Real data from |
|---|---|---|
| `phone3d/` | body, materials, studio light | - |
| `PhoneWindow` | the window, poses, sleeping | - |
| `PhoneHome` | home and search | `AppSource`, weather and wallpaper services |
| `PhoneControl` | control centre | `QuickSource`, `MediaSource`, `BrightnessService` |
| `PhoneNotes` | notifications | `NotificationSource` |
| `BarNotice` | the line and the count on the bar | `NotificationSource`, a new `notify.style` value |
| `SpectrumService` | the one audio source | the output's monitor, never the microphone |

Existing IPC names and key binds keep working. Settings and Super+P stay on the old body in this round.

## Rules learnt from the prototype

- Never hand an interactive item to a 3D texture: Qt then stops sending it the mouse for good. Give it a
  `ShaderEffectSource` copy.
- Never hide and re-show a window that holds a `View3D`: Qt 6.12.1 aborts. Move it to the lowest layer instead.
  Destroying the window and building a new one is safe (see step 1's results).
- Test on the Intel GPU. The desktop runs there, and the NVIDIA card's 4 GB belongs to games.

## Step 1: results (2026-12-22, Intel Iris Xe, off-screen 1080p, a busy machine)

What the phone adds to its shell, in MB. "GPU" is what the process holds from the Intel driver, which is system RAM too.

| | Old: memory | Old: GPU | New: memory | New: GPU |
|---|---:|---:|---:|---:|
| Open | 82 | 426 | 154 | 229 |
| Unloaded | 27 | 4 | 74 | 9 |

- Open, the new phone needs about a quarter less in total. Unloaded, it keeps about 50 MB more, once: it does not grow.
- 10, 8 and 6 rounds of destroy and rebuild: no crash. The first opening after an unload takes 0.4 to 1.2 s.
- Hidden: 0 % CPU and no audio analysis. The analyser needs 23 MB and 2 to 4 % of a core while something shows it.
- Opening a warm phone and turning it: about 60 fps. In the second it is built, frames of 100 to 230 ms were seen.
- Decision: affordable, go on. Not yet measured inside Mizu itself, where some of the memory is shared.

## Step 2: what landed (2026-12-22)

`modules/mizu/oneplus/`, chosen with Settings > Quick > Phone model (`phone.model`: classic | oneplus).

- Real data: Wi-Fi, Bluetooth, sound, brightness, the toggles, media, notifications, apps by use. The Wi-Fi, Bluetooth,
  sound and Night Light lists are the Quick Panel's own dialogs, opened by a long press or a right click.
- The Quick Panel and the launcher hand their openings over (`successor`), so key binds, IPC and the bar need no change.
  Settings, the power menu, the clipboard and the other search cards still open the classic phone.
- Until step 3, notifications use the corner cards while the "phone" style is chosen.
- Memory inside Mizu, in MB (process + GPU): open 502 + 381, the classic phone 442 + 634. Unloaded after four rounds
  402 + 207 against 401 + 219.
- Not seen yet: the real desktop, two monitors, real playing media, a monitor whose brightness can be set.

## Step 5 and the new body: what landed (2026-12-22)

- **Model:** `scripts/phone/make_oneplus13.py` models it in Blender from OnePlus' own pictures; `build-oneplus13.sh` rebuilds
  `assets/phones/oneplus-13`. `add-phone.sh <model> <id>` turns any GLB, OBJ, FBX, STL or USD into another phone, in
  `~/.local/share/mizu/phones`. Both go through `import_phone.py`; the shell reads its `phone.json` itself, because Qt's
  own runtime loader needs the assimp package, which is not installed.
- **In the hand:** right drag turns it freely (a quaternion, about the screen's axes) and it coasts. Less than 7 px is still a
  right click. Wheel: zoom. Escape, a double right click, or a tap on the display or beside the phone: back to the front.
- **Side keys:** volume (repeats while held), power (short: display off with a glowing clock; held: power menu), alert slider
  (Do Not Disturb). They work standing and turned. The flash is a lamp.
- **Moved over:** Settings (the phone lies on its side), the power menu, Super+P, calculator, clipboard, emoji, web search.
- **Removed:** the tilted 2.5D bodies, their stages, launcher and quick panel, the rising-phone alert, and files nothing
  reached. IPC names and key binds are unchanged.
- `scripts/dev/try-shell.sh` runs a checkout in place of the installed shell and brings that back afterwards.

## Must hold before it is merged

- 60 fps while it moves on the Intel GPU at 1080p.
- Hidden: no frames drawn, and no audio analysis unless something visible shows it.
- Memory measured against the old phone in the same session, and accepted by the user.
- Both monitors, light and dark, and the real desktop checked by eye.
- Every gesture in `try.sh` covered by a test in the repository.

## Order

1. Sleeping, unloading and memory: proves the 3D body is affordable. If it is not, stop here and reconsider.
2. Phone with real control centre, notifications and apps, behind the setting.
3. Notifications on the bar.
4. Spectrum and dot matrix.
5. Make it the default; move Settings and Super+P over; delete the old body.

## Left out

Widgets on the desktop, the rest of the bar, wallpaper depth and the P3R rice: each gets its own design.
