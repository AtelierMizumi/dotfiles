#!/usr/bin/env bash
# Installs or removes the "Niri (OnePlus 13)" SDDM Wayland session entry.
#
# Usage:
#   install-session.sh [--dry-run] [--uninstall]
#
# Writes /usr/local/share/wayland-sessions/niri-oneplus.desktop (mode 644).
# Pass --dry-run to preview the action without modifying the system.
set -euo pipefail

here=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)
src="$here/niri-oneplus.desktop"
dest="/usr/local/share/wayland-sessions/niri-oneplus.desktop"
dry_run=0
uninstall=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --uninstall) uninstall=1 ;;
    -h|--help)
      sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "install-session.sh: unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

if (( uninstall )); then
  if (( dry_run )); then
    echo "DRY-RUN: rm -f $dest"
    exit 0
  fi
  if [[ $EUID -ne 0 ]]; then
    echo "install-session.sh: run with sudo to remove $dest" >&2
    exit 1
  fi
  rm -f "$dest"
  echo "removed $dest"
  exit 0
fi

[[ -f "$src" ]] || { echo "install-session.sh: missing $src" >&2; exit 1; }

if (( dry_run )); then
  echo "DRY-RUN: install -Dm644 $src $dest"
  exit 0
fi

if [[ $EUID -ne 0 ]]; then
  echo "install-session.sh: run with sudo to install $dest" >&2
  exit 1
fi

install -Dm644 "$src" "$dest"
echo "installed $dest"
