#!/usr/bin/env bash
# Puts the Mizu login screen (sddm/mizu) in place, or stops using it. Needs root:
#   sudo bash scripts/install-sddm-mizu.sh            install and select it
#   sudo bash scripts/install-sddm-mizu.sh --remove   go back to the theme that was selected before
#   bash scripts/install-sddm-mizu.sh --picture OUT   only make the blurred wallpaper (no root)
# Other themes and their settings files are left alone: this adds one theme folder and one drop-in that is read last.
# --remove takes the drop-in away and leaves the folder, which does nothing by itself.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
THEME=${MIZU_SDDM_THEMES:-/usr/share/sddm/themes}/mizu
CONF=${MIZU_SDDM_CONF:-/etc/sddm.conf.d}/30-mizu.conf

# The lockscreen's wallpaper, blurred and darkened, as the invoking user.
picture() {
  local state="${XDG_CACHE_HOME:-$HOME/.cache}/mizu/state/wallpaper" wall
  [[ -r "$state" ]] || return 1
  wall=$(<"$state")
  [[ -f "$wall" ]] || return 1
  ffmpeg -v error -y -i "$wall" -frames:v 1 \
    -vf "scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,gblur=sigma=34,colorlevels=romax=0.62:gomax=0.62:bomax=0.62" \
    -q:v 3 -f mjpeg "$1"
}

case "${1:-}" in
  --picture)
    [[ $# -eq 2 ]] || { echo "usage: $0 --picture OUT" >&2; exit 64; }
    picture "$2" || { echo "no wallpaper to blur" >&2; exit 1; }
    exit 0 ;;
  --remove | "") ;;
  *) echo "usage: $0 [--remove | --picture OUT]" >&2; exit 64 ;;
esac

if [[ $EUID -ne 0 && -z "${MIZU_SDDM_THEMES:-}" ]]; then
  echo "Run it with sudo: sudo bash $0 ${1:-}" >&2
  exit 1
fi

if [[ "${1:-}" == --remove ]]; then
  if [[ -f "$CONF" ]]; then
    unlink "$CONF"
  fi
  echo "The theme chosen in the other files of $(dirname "$CONF") is used again."
  exit 0
fi

install -d -m 755 "$THEME" "$(dirname "$CONF")"
install -m 644 "$HERE"/sddm/mizu/{Main.qml,metadata.desktop,theme.conf} "$THEME/"

# The picture is made as the user it belongs to, never as root, and comes over a pipe.
if [[ $EUID -eq 0 && -n "${SUDO_USER:-}" ]]; then
  home=$(getent passwd "$SUDO_USER" | cut -d: -f6)
  made=$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$home" bash "$0" --picture - 2>/dev/null | base64 -w0) || made=""
else
  made=$(picture - 2>/dev/null | base64 -w0) || made=""
fi
if [[ -n "$made" ]]; then
  base64 -d <<<"$made" >"$THEME/background.jpg"
  chmod 644 "$THEME/background.jpg"
else
  echo "No wallpaper could be read: the background stays plain."
fi

printf '[Theme]\nCurrent=mizu\n' >"$CONF"
chmod 644 "$CONF"
echo "The login screen is now Mizu. Go back with: sudo bash $0 --remove"
