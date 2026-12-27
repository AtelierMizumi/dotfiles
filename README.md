# Mizumi's Linux desktops

Three desktops for Arch Linux and the [niri](https://github.com/YaLTeR/niri) scrolling compositor. They look nothing alike, so pick one: its picture opens its own page, with what it does and how to install it.

[Tiếng Việt](README.vi.md)

## Mizu v3

[![Mizu v3: clock, weather and calendar on the wallpaper, and a 3D phone holding the controls](docs/screenshots/v3-control.jpg)](docs/rices/mizu-v3/README.md)

A glass shell that takes its colours from the wallpaper, with a 3D OnePlus 13 as the control centre. The one I'd start with.

**[Open Mizu v3 →](docs/rices/mizu-v3/README.md)**

## P3R

[![The Persona 3 Reload Camp Menu over a desktop](https://raw.githubusercontent.com/AtelierMizumi/p3r-linux-rice/main/docs/screenshots/2026-12-menu.jpg)](https://github.com/AtelierMizumi/p3r-linux-rice#readme)

The *Persona 3 Reload* menu as a working desktop, from the boot screen to the app launcher. Written in Rust and Vulkan, it lives in a repository of its own. You need your own copy of the game: no game files are included.

**[Open P3R →](https://github.com/AtelierMizumi/p3r-linux-rice#readme)** · [Try the menu in your browser](https://p3r-menu.minhthuan.dev/)

## Mizu Live2D

[![The earlier Mizu: a bar of coloured pills over an illustrated wallpaper](https://raw.githubusercontent.com/AtelierMizumi/dotfiles/feat/mizu-l2d/docs/screenshots/desktop.jpg)](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d#readme)

The Mizu before v3: a bar of coloured pills, and an optional Live2D character as the wallpaper that reacts to the mouse.

**[Open Mizu Live2D →](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d#readme)**

## Install on a new machine

```sh
git clone https://github.com/AtelierMizumi/dotfiles
cd dotfiles
./install.sh p3r --assets ~/p3r-assets.tar.gz    # the Persona 3 Reload desktop
./install.sh mizu                                # or Mizu v3
```

`install.sh` asks before it starts, uses `sudo` only where it must, and leaves the desktop you have alone; `--dry-run` prints what it would do. It needs `git` first (`sudo pacman -Syu git` or `sudo dnf install git`).

- **P3R** runs on Arch and its relatives, Fedora and openSUSE Tumbleweed. The assets come from your own copy of the game: save them on a machine that has the desktop with `./install.sh p3r --export-assets ~/p3r-assets.tar.gz`, or [build them](https://github.com/AtelierMizumi/p3r-linux-rice/blob/main/docs/install-assets.md).
- **Mizu v3** knows the packages of Arch and its relatives only. It stops if files of yours are in the way; `--backup` moves them aside.

To update: `./install.sh p3r --update` or `./install.sh mizu --update`.

## Compare

| | Mizu v3 | P3R | Mizu Live2D |
|---|---|---|---|
| **Good for** | Everyday use | *Persona 3 Reload* fans | A character on the wallpaper |
| **Built with** | Quickshell | Rust, Vulkan, Quickshell | Quickshell |
| **You also need** | Nothing | Your copy of the game | A Live2D model |
| **Where** | this branch | [p3r-linux-rice](https://github.com/AtelierMizumi/p3r-linux-rice) | [`feat/mizu-l2d`](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d) |

All three keep out of KDE Plasma's way: each is a separate choice on the login screen.

> [!WARNING]
> These are personal setups, tuned for one laptop with Intel and NVIDIA graphics. Read them before you run them.

## In this branch

Mizu v3 and what it needs: [`quickshell/`](quickshell) (the shell), [`niri/`](niri) (compositor), [`noctalia/`](noctalia) (a second shell in reserve), [`pipewire/`](pipewire) (sound), [`scripts/`](scripts), [`tests/`](tests) and [`docs/`](docs). The [specification](SPECIFICATION.md) has the details.
