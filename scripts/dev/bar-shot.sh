#!/usr/bin/env bash
# Pictures of the glass bar in the nested shell: at rest and with each island grown.
#   bar-shot.sh <output directory> [WxH] [position]
set -euo pipefail

OUT=$(realpath -m -- "${1:?usage: bar-shot.sh <output directory> [WxH] [position]}")
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
work=$(mktemp -d)
export MIZU_DEV_STATE="$work/state" MIZU_DEV_SIZE=${2:-1920x1080} MIZU_SPECTRUM_DEMO=1
# The graphics card belongs to a game while one runs.
pgrep -f com.YoStarEN.AzurLane >/dev/null && export LIBGL_ALWAYS_SOFTWARE=1
nested() { bash "$HERE/nested-shell.sh" "$@"; }
trap 'cp "$work/state/qs.log" "$OUT/qs.log" 2>/dev/null || true; nested stop || true; rm -rf -- "$work"' EXIT
mkdir -p "$OUT"

# The user's own palette, so the pictures look like their desktop.
mkdir -p "$work/state/sandbox-home/.cache/mizu"
[[ -z "${SHOT_OWN_COLOURS:-}" ]] || cp "$HOME/.cache/mizu/tokens.json" "$work/state/sandbox-home/.cache/mizu/"
nested start "$SHELL_DIR" >/dev/null
sleep 6
nested ipc call barstyle set glass
[[ -z "${3:-}" ]] || nested ipc call barposition set "$3"
nested ipc call options set bar.resources true >/dev/null
nested player
sleep 4
nested run ghostty >/dev/null 2>&1 || true
sleep 1
for side in none left center right; do
  nested ipc call barprobe grow "$side" >/dev/null
  sleep 1.6
  shot=$(nested shot "$side")
  for _ in 1 2 3 4 5 6; do [[ -s "$shot" ]] && break; sleep 0.5; done
  cp "$shot" "$OUT/$side.png"
done
nested ipc call barprobe geometry
