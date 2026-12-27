#!/usr/bin/env bash
# Installs one of the desktops of this repository on a fresh or a used Linux. Run as yourself; sudo is asked for where
# it is needed. Nothing of the desktop you have now is removed: each one is a choice of its own at the login screen.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
P3R_URL="${P3R_URL:-https://github.com/AtelierMizumi/p3r-linux-rice}"
p3r_dir="${XDG_DATA_HOME:-$HOME/.local/share}/rices/p3r-linux-rice"
# What `stow` links into the home folder for Mizu. The other folders hold settings for one certain laptop.
STOWED=(niri noctalia quickshell)

usage() {
  cat <<'EOF'
usage: ./install.sh p3r  [--dir DIR] [options of P3R's scripts/setup.sh, such as --assets FILE]
       ./install.sh mizu [--backup] [--no-packages] [--yes] [--dry-run]
       ./install.sh p3r --update | ./install.sh mizu --update

  p3r    the Persona 3 Reload desktop: gets its repository, then runs its own setup. You need assets from your game.
  mizu   Mizu v3, the glass shell on niri. Its packages are known for Arch and its relatives.

  --dir DIR      where P3R's repository is or goes (default ~/.local/share/rices/p3r-linux-rice)
  --backup       move files of yours that are in the way to ~/.local/state/dotfiles/, instead of stopping
  --no-packages  install no packages
  --yes          do not ask
  --dry-run      only say what would happen
EOF
}
say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
run() { if [[ "$dry" -eq 1 ]]; then printf '[dry-run]'; printf ' %q' "$@"; echo; else "$@"; fi; }

dry=0
which="${1:-}"
[[ $# -eq 0 ]] || shift
case "$which" in
  p3r | mizu) ;;
  -h | --help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
[[ "$(id -u)" -ne 0 ]] || die "run it as yourself, not as root"
have git || die "git is needed first: sudo pacman -Syu git, or sudo dnf install git"

install_p3r() {
  local -a pass=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dir) p3r_dir="${2:?--dir needs a folder}"; shift 2 ;;
      --assets | --export-assets) pass+=("$1" "$(realpath -m -- "${2:?$1 needs a file}")"); shift 2 ;;
      --dry-run) dry=1; pass+=("$1"); shift ;;
      *) pass+=("$1"); shift ;;
    esac
  done
  if [[ ! -e "$p3r_dir" ]]; then
    say "Getting P3R into $p3r_dir"
    run git clone "$P3R_URL" "$p3r_dir"
    [[ -e "$p3r_dir" ]] || return 0 # a dry run on a machine without it
  fi
  [[ -x "$p3r_dir/scripts/setup.sh" ]] || die "$p3r_dir has no scripts/setup.sh; is it an old version? Try: git -C $p3r_dir pull"
  exec "$p3r_dir/scripts/setup.sh" "${pass[@]}"
}

mizu_packages() {
  echo "stow sddm niri quickshell noctalia xwayland-satellite xdg-desktop-portal-gnome xdg-desktop-portal-gtk qt6-declarative qt6-quick3d qt6-multimedia ghostty nautilus wl-clipboard cliphist brightnessctl playerctl libnotify networkmanager bluez-utils wireplumber pipewire-pulse libpulse upower power-profiles-daemon polkit fcitx5 fcitx5-unikey fcitx5-mozc noto-fonts-cjk python curl jq bubblewrap"
}

# Paths below the home folder that stow would have to replace.
in_the_way() {
  local package file target
  for package in "${STOWED[@]}"; do
    while IFS= read -r file; do
      target="$HOME/$file"
      [[ -e "$target" || -L "$target" ]] || continue
      [[ "$(readlink -f "$target")" == "$ROOT/$package/$file" ]] || printf '%s\n' "$file"
    done < <(cd "$ROOT/$package" && find . -type f -printf '%P\n')
  done
}

install_mizu() {
  local backup=0 packages=1 yes=0 update=0 answer keep file
  local -a ask=() wanted=() blocked=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --backup) backup=1 ;;
      --no-packages) packages=0 ;;
      --yes | -y) yes=1 ;;
      --dry-run) dry=1 ;;
      --update) update=1; packages=0; yes=1 ;;
      *) usage >&2; exit 2 ;;
    esac
    shift
  done
  # Plasma writes to its own files while it runs, which nobody could tell from a change of ours (CLAUDE.md).
  if [[ "$dry" -eq 0 ]] && pgrep -x plasmashell >/dev/null; then die "log out of Plasma first and run this from a console (Ctrl+Alt+F3)"; fi
  if [[ "$packages" -eq 1 ]] && ! have pacman; then
    die "Mizu's packages are only known for Arch and its relatives. Install these yourself, then use --no-packages: $(mizu_packages)"
  fi
  if [[ "$yes" -eq 0 && "$dry" -eq 0 ]]; then
    read -rp "Install Mizu v3 from $ROOT? It was made for one laptop; read docs/rices/mizu-v3/README.md first. [y/N] " answer
    [[ "$answer" == [yY]* ]] || exit 1
  fi
  if [[ "$update" -eq 1 ]]; then
    [[ -z "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]] || die "$ROOT has changes of your own; commit them first"
    run git -C "$ROOT" pull --ff-only
  fi

  mapfile -t blocked < <(in_the_way)
  if [[ ${#blocked[@]} -gt 0 && "$backup" -eq 0 ]]; then
    printf '  ~/%s\n' "${blocked[@]}" >&2
    die "these files are in the way. Use --backup to move them aside"
  fi
  if [[ "$packages" -eq 1 ]]; then
    say "Packages"
    [[ "$yes" -eq 0 ]] || ask=(--noconfirm)
    read -r -a wanted <<< "$(mizu_packages)"
    run sudo pacman -Syu --needed "${ask[@]}" "${wanted[@]}"
  fi
  [[ "$dry" -eq 1 ]] || have stow || die "stow is missing"
  if [[ ${#blocked[@]} -gt 0 ]]; then
    keep="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/before-mizu-$(date +%Y%m%d-%H%M%S)"
    say "Your files go to $keep"
    for file in "${blocked[@]}"; do
      run mkdir -p "$keep/$(dirname "$file")"
      run mv -- "$HOME/$file" "$keep/$file"
    done
  fi

  say "Links"
  run stow --no-folding -d "$ROOT" -t "$HOME" "${STOWED[@]}"
  if [[ ! -e "$CONFIG/niri/shell" ]]; then
    if [[ "$dry" -eq 1 ]]; then echo "[dry-run] write mizu to $CONFIG/niri/shell"; else echo mizu >"$CONFIG/niri/shell"; fi
  fi
  if [[ "$dry" -eq 0 ]] && have niri; then niri validate -c "$CONFIG/niri/config.kdl" || die "niri does not accept the config"; fi
  # A fresh minimal system has no login screen at all. One that is there is left alone.
  if [[ ! -e "${DISPLAY_MANAGER_LINK:-/etc/systemd/system/display-manager.service}" ]] && { have sddm || [[ "$dry" -eq 1 ]]; }; then
    run sudo systemctl enable sddm.service
    run sudo systemctl set-default graphical.target
  fi
  say "Done"
  echo "Log out and choose Niri. Undo: stow -D --no-folding -d $ROOT -t $HOME ${STOWED[*]}"
}

"install_$which" "$@"
