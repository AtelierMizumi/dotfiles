#!/usr/bin/env bash
# What does the blur behind the glass cost niri? Compares `xray true` (the wallpaper alone, blurred once) with `xray false`
# (everything below) while nothing moves, while something in a pane moves and while the wallpaper moves. Drawn on the CPU,
# so niri's CPU time per picture stands for the work a graphics card would do: compare the numbers, do not take them as they
# are.
#   blur-cost.sh [seconds per state]
set -euo pipefail

EACH=${1:-3}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
work=$(mktemp -d)
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 QT_LOGGING_RULES="qt.scenegraph.time.renderloop.debug=true" MIZU_DEV_SIZE=1280x720 PROOF_WALL="$work/wall.png"
trap 'for d in "$work"/*/state; do MIZU_DEV_STATE="$d" bash "$HERE/nested-shell.sh" stop || true; done; rm -rf -- "$work"' EXIT
python3 -I -c 'import os, sys
from PIL import Image
Image.frombytes("RGB", (240, 135), os.urandom(240 * 135 * 3)).resize((960, 540), Image.NEAREST).save(sys.argv[1])' "$PROOF_WALL"

measure() {  # <name> <on|off|true|false>
  local f g dir="$work/${1// /-}" pid a b what
  mkdir -p "$dir/root" "$dir/dev"
  cp "$HERE/nested-shell.sh" "$dir/dev/"
  sed '/^\/\/ Glass:/,/^}$/d' "$HERE/nested-niri.kdl" >"$dir/dev/nested-niri.kdl"      # without the shell's own rule
  [[ "$2" == true || "$2" == false ]] &&
    printf 'layer-rule {\n    match namespace="^mizu-"\n    exclude namespace="^mizu-wallpaper$"\n    background-effect { xray %s; }\n}\n' "$2" >>"$dir/dev/nested-niri.kdl"
  for part in modules services scripts assets palette data; do [[ -e "$SHELL_DIR/$part" ]] && ln -s "$SHELL_DIR/$part" "$dir/root/$part"; done
  cp "$HERE/blur-proof/shell.qml" "$dir/root/"
  export MIZU_DEV_STATE="$dir/state"
  bash "$dir/dev/nested-shell.sh" start "$dir/root" >/dev/null
  sleep 3
  pid=$(sed -n 1p "$MIZU_DEV_STATE/env" | grep -oE '[0-9]+\.sock$' | tr -dc 0-9)      # niri.wayland-2.<pid>.sock
  [[ "$2" == off ]] || bash "$dir/dev/nested-shell.sh" ipc call proof place >/dev/null
  printf '%-22s' "$1"
  for what in "" pane wall; do
    bash "$dir/dev/nested-shell.sh" ipc call proof stir "$what" >/dev/null
    sleep 1
    f=$(grep -c 'frame rendered' "$MIZU_DEV_STATE/qs.log" || true)
    a=$(awk '{print $14 + $15}' "/proc/$pid/stat")
    sleep "$EACH"
    b=$(awk '{print $14 + $15}' "/proc/$pid/stat")
    g=$(grep -c 'frame rendered' "$MIZU_DEV_STATE/qs.log" || true)
    if ((g - f > EACH)); then
      printf '%8s: %4d ms a frame (%d/s)' "${what:-still}" $(((b - a) * 1000 / $(getconf CLK_TCK) / (g - f))) $(((g - f) / EACH))
    else
      printf '%8s: %4d %% of a core' "${what:-still}" $(((b - a) * 100 / $(getconf CLK_TCK) / EACH))
    fi
  done
  echo
  bash "$dir/dev/nested-shell.sh" stop
}

measure "no pane" off
measure "xray left out" on
measure "xray true" true
measure "xray false" false
