# Mizu dotfiles

My Arch Linux desktop: the [niri](https://github.com/YaLTeR/niri) scrolling compositor, a glass shell written in [Quickshell](https://quickshell.outfoxxed.me), and a 3D phone that holds the controls. It is installed next to KDE Plasma, which stays as it was.

![Mizu v3 with a clock, a weather card and the control centre inside a 3D phone](docs/screenshots/v3-control.jpg)

[Install](#install) · [Shortcuts](#shortcuts) · [Specification](SPECIFICATION.md) · [Tiếng Việt](README.vi.md)

![Mizu v3 with another wallpaper: clock, weather, calendar and lyrics](docs/screenshots/v3-desktop.jpg)

## What's in it

- **One glass look.** Bar, widgets, panels and the phone share the same surface, and take their colours from the wallpaper.
- **A phone for a control centre.** A OnePlus 13 modelled in Blender holds the app drawer, Wi-Fi, sound, brightness and media. Drag with the right button to turn it.
- **Your real phone, too.** Connect an Android phone with USB debugging and scrcpy shows it inside the drawn one. So far this is tested on an emulator only.
- **Widgets for the day.** Clock, weather, calendar with read-only Google Calendar sync, notes and synced lyrics.
- **A Live2D wallpaper,** if you want one, through [mizu-l2d](https://github.com/AtelierMizumi/mizu-l2d).
- **Three keyboards in one key.** English, Vietnamese and Japanese through Fcitx5.
- **A second shell in reserve.** If Mizu misbehaves, `scripts/switch-shell.sh noctalia` changes to [Noctalia](https://github.com/noctalia-dev/noctalia).

## Which branch?

| Branch | What it is |
|---|---|
| [`main`](https://github.com/AtelierMizumi/dotfiles/tree/main) | The earlier Mizu, with a picture as wallpaper |
| [`feat/mizu-l2d`](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d) | The earlier Mizu with the Live2D wallpaper |
| [`feat/design-v3-desktop`](https://github.com/AtelierMizumi/dotfiles/tree/feat/design-v3-desktop) | **Mizu v3**, the one described and pictured here. Still changing daily |

## Install

> [!WARNING]
> These are personal dotfiles, tuned for one laptop (Intel and NVIDIA graphics, Arch Linux, Plasma already installed). Read them before you run them.

To look around first, run the shell in a nested niri with its own private home directory:

```sh
git clone -b feat/design-v3-desktop https://github.com/AtelierMizumi/dotfiles
cd dotfiles
scripts/dev/nested-shell.sh start quickshell/.config/quickshell/mizu
scripts/dev/nested-shell.sh shot preview    # saves a screenshot and prints its path
scripts/dev/nested-shell.sh stop
```

To install for real, follow the runbook below. Every phase ends on a check that must pass, and `scripts/check-plasma-intact.sh` confirms that Plasma's files did not change.

<details>
<summary><b>Install runbook, step by step from a TTY</b></summary>

### Why `niri-portals.conf` exists
The user-level `~/.config/xdg-desktop-portal/portals.conf` normally routes interfaces to Plasma portals. A desktop-specific `niri-portals.conf` in the same directory takes precedence under `XDG_CURRENT_DESKTOP=niri`, ensuring niri receives `xdg-desktop-portal-gnome` which **ScreenCast** (Discord screen sharing) requires, while Plasma continues using `kde-portals.conf`.

### Verification commands
Run `scripts/check-plasma-intact.sh <command>` (Exit code: `0` = OK, `1` = violation, `2` = usage error):
- `snapshot` / `compare`: Hashes `kdeglobals`, `kdedefaults/kdeglobals`, `mimeapps.list`, `gtk-3.0/settings.ini`, `gtk-4.0/settings.ini`, `xdg-desktop-portal-kderc`, `xdg-desktop-portal/portals.conf`, `xdg-desktop-portal/kde-portals.conf`, and gsettings `color-scheme` / `gtk-theme`. **Refuses to run while `plasmashell` is running** to prevent false positives.
- `packages`: Validates that `xdg-desktop-portal-kde`, `plasma-desktop`, and `sddm` remain fully installed with zero missing files.
- `noctalia`: Verifies live and repo configurations. All built-in and community templates must be disabled, and `sync_color_scheme` must be false.

### Install runbook (driven from a TTY)

Every phase ends on a gate that must pass before the next one. Lines starting with `sudo` are yours to run, in a
**second VT** (for example Ctrl+Alt+F4), not through the Claude Code prompt: the password prompt and the sandbox make
`sudo` unreliable there. Read pacman's prompt and **abort** if it removes or replaces any `plasma-*`, `kde-*` or
`xdg-desktop-portal-kde` package.

#### Before you leave Plasma
1. **Merge.** In `~/Projects/Tools/dotfiles`: `git merge --ff-only worktree-niri-noctalia-spec`.
2. **Check free space.** `df -h /`.
3. **Test the console font.** On a TTY run `printf 'Tiếng Việt: ơ ư ạ ế\n'`.
4. **Start session in main checkout** (`cd ~/Projects/Tools/dotfiles && claude`).

#### Phases
**You must keep plasmashell stopped from the snapshot to the final compare.** Plasma rewrites some checked files itself,
so a Plasma login in between makes `compare` report false positives you cannot tell from real changes.

1. **Leave Plasma and snapshot.**
   From a TTY run `loginctl terminate-session <id>`. Press Ctrl+Alt+F3, log in, run `scripts/check-plasma-intact.sh snapshot`.
2. **Smoke test the compositor with the untouched config.**
   This smoke test separates compositor and hybrid-GPU problems from shell problems. Pick the Niri session from SDDM greeter. Read which render node niri chose: `journalctl --user -u niri -b | rg -i 'render|device|drm'`. Log out of niri, return to TTY (Ctrl+Alt+F3), and run `scripts/check-plasma-intact.sh compare` (exit 0).
3. **Packages.**
   If sync database is stale, run `sudo pacman -Syu` (never `pacman -Sy` alone). Then:
   `sudo pacman -S stow noctalia xwayland-satellite xdg-desktop-portal-gnome`, followed by `scripts/check-plasma-intact.sh packages`.
   Optional, user-level (no sudo): anime terminal client `uv tool install "fastanime[standard]"` (needs `mpv`, already in the repo set). Then the user logs in to AniList with `fastanime anilist auth`; never enter that password through an agent.
4. **Stow both packages, then gate.**
   ```sh
   mv ~/.config/niri/config.kdl ~/.config/niri/config.kdl.bak.$(date +%F)
   stow -n -v --no-folding -t ~ niri noctalia    # dry run, expect no conflicts
   stow --no-folding -t ~ niri noctalia
   ```
   Run `scripts/check-plasma-intact.sh noctalia` before logging into niri again. Run `noctalia config validate` with **no argument**. Pass = exit 0 and no line starting with `WARN` or `ERROR`.
5. **Log into niri with the full config.**
   Confirm colors follow wallpaper and screen share works. Log out, return to TTY, and run `scripts/check-plasma-intact.sh compare` and `scripts/check-plasma-intact.sh noctalia`.
6. **Plasma last.**
   Only then log into Plasma and confirm it behaves normally, and that file dialogs are still the KDE ones.

#### Rollback
```sh
stow -D --no-folding -t ~ noctalia niri
rm -r ~/.local/state/noctalia ~/.cache/noctalia
mv ~/.config/niri/config.kdl.bak.<date> ~/.config/niri/config.kdl
```

#### Gaming & Discrete GPU
1. Use discrete GPU through `prime-run` (e.g. `prime-run mangohud %command%`).
2. Log with MangoHud (`Shift_L+F2`).
</details>

## Shortcuts

| Key | Action |
|---|---|
| <kbd>Mod</kbd> + <kbd>Return</kbd> / <kbd>Mod</kbd> + <kbd>T</kbd> | Launch Terminal (**Ghostty**) |
| <kbd>Mod</kbd> + <kbd>B</kbd> | Launch Web Browser (**Zen Browser**) |
| <kbd>Mod</kbd> + <kbd>E</kbd> | Launch File Manager (**Nautilus**) |
| <kbd>Mod</kbd> + <kbd>D</kbd> | Toggle App Launcher |
| <kbd>Mod</kbd> + <kbd>S</kbd> | Toggle Quick Settings Center |
| <kbd>Mod</kbd> + <kbd>Alt</kbd> + <kbd>S</kbd> | Toggle Desktop Settings & Wallpaper Picker |
| <kbd>Mod</kbd> + <kbd>BackSpace</kbd> | Cycle Input Method (US ➔ VN ➔ JP) |
| <kbd>Mod</kbd> + <kbd>Shift</kbd> + <kbd>S</kbd> | Interactive Area Screenshot |
| <kbd>Mod</kbd> + <kbd>H</kbd> / <kbd>J</kbd> / <kbd>K</kbd> / <kbd>L</kbd> | Navigate Column Focus (Left / Down / Up / Right) |
| <kbd>Mod</kbd> + <kbd>Shift</kbd> + <kbd>H</kbd> / <kbd>J</kbd> / <kbd>K</kbd> / <kbd>L</kbd> | Move Column Position |

`Mod` is the Super key. The full list is in [docs/USAGE.md](docs/USAGE.md) (Vietnamese).

## Everyday commands

```sh
scripts/switch-shell.sh status      # which shell is running
scripts/switch-shell.sh toggle      # change between Mizu and Noctalia
bash tests/run-all.sh               # run the test suite
```

`scripts/session/install-session.sh` adds this branch to the login screen as its own session, **Niri (OnePlus 13)**. Preview it with `--dry-run`, undo it with `--uninstall`.

## Find your way around

| Path | What |
|---|---|
| [`quickshell/`](quickshell) | The Mizu shell |
| [`niri/`](niri) | Compositor config and session scripts |
| [`noctalia/`](noctalia) | The fallback shell's config |
| [`pipewire/`](pipewire) | Headphone EQ and microphone setup |
| [`scripts/`](scripts), [`tests/`](tests) | Installers, checks and tests |
| [`docs/`](docs) | Usage, performance notes and decisions |
