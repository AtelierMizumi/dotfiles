#!/usr/bin/env bash
# Wire Spotify + Spicetify to this rice: theme "mizu" (colors from the shell palette) and the adblock extension.
# Run after `paru -S --needed spotify spicetify-cli` and `sudo chown -R "$USER" /opt/spotify`, once Spotify has been
# opened and closed once so its prefs exist. Safe to re-run.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SRC="$ROOT/spotify"
CFG="${SPICETIFY_CONFIG_DIR:-$HOME/.config/spicetify}"

command -v spicetify >/dev/null || { echo "spicetify is not installed (paru -S spicetify-cli)" >&2; exit 1; }
[[ -w /opt/spotify ]] || { echo "/opt/spotify is not writable: sudo chown -R \"\$USER\" /opt/spotify" >&2; exit 1; }
if [[ -n $(find /opt/spotify -perm -o+w -not -type l -print -quit) ]]; then
  echo "/opt/spotify is world-writable: sudo chown -R \"\$USER\" /opt/spotify && sudo chmod -R o-w /opt/spotify" >&2
  exit 1
fi

spicetify >/dev/null 2>&1 || true # first run creates $CFG/config-xpui.ini
mkdir -p "$CFG/Themes/mizu" "$CFG/Extensions"
ln -sfn "$SRC/user.css" "$CFG/Themes/mizu/user.css"
ln -sfn "$SRC/adblock.js" "$CFG/Extensions/adblock.js"

python3 -I -B "$ROOT/scripts/spotify-theme-sync.py" --no-apply

spicetify config current_theme mizu color_scheme mizu
spicetify config extensions adblock.js
spicetify backup apply

mkdir -p "$HOME/.config/systemd/user"
for unit in spotify-theme-sync.service spotify-theme-sync.path; do
  ln -sfn "$ROOT/systemd/.config/systemd/user/$unit" "$HOME/.config/systemd/user/$unit"
done
systemctl --user daemon-reload
systemctl --user enable --now spotify-theme-sync.path
echo "done: Spotify now follows the Mizu palette"
