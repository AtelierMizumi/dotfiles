#!/usr/bin/env bash
# Does the compositor's blur stay inside the glass? Shows three panes in the nested niri, shoots the screen with and
# without them and runs check-edges.py on each. Draws on the CPU, so a game can go on running.
#   blur-proof.sh [output directory]
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
work=$(mktemp -d)
OUT=${1:-$work}
mkdir -p "$OUT" "$work/root"
export MIZU_DEV_STATE="$work/state" MIZU_DEV_SIZE=1280x720 LIBGL_ALWAYS_SOFTWARE=1 PROOF_WALL="$work/wall.png"
nested() { bash "$HERE/nested-shell.sh" "$@"; }
trap 'nested stop || true; rm -rf -- "$work"' EXIT

for part in modules services scripts assets palette data; do
  [[ -e "$SHELL_DIR/$part" ]] && ln -s "$SHELL_DIR/$part" "$work/root/$part"
done
cp "$HERE/blur-proof/shell.qml" "$work/root/shell.qml"
python3 -I -c '
import random, sys
from PIL import Image
r = random.Random(7)
im = Image.new("RGB", (160, 90)); im.putdata([(r.randrange(256), r.randrange(256), r.randrange(256)) for _ in range(160 * 90)])
im.resize((640, 360), Image.NEAREST).save(sys.argv[1])' "$PROOF_WALL"

nested start "$work/root"
sleep 4
nested shot without >/dev/null
nested ipc call proof place
sleep 2
nested shot with >/dev/null
cp "$work/state/shots/"{with,without}.png "$OUT/"
nested log 200 | grep -iE 'error|background.?effect|blur' | grep -v 'built against' || true

result=0
while read -r name x y w h r power; do
  echo "== $name"
  python3 -B "$HERE/check-edges.py" "$OUT/with.png" "$OUT/without.png" "$x" "$y" "$w" "$h" "$r" "$power" || result=1
done <<'PANES'
bar(top) 100 10 430 42 21 2
panel(overlay) 700 200 356 300 40 2.6
widget(background) 100 300 392 176 38 2.6
PANES
exit "$result"
