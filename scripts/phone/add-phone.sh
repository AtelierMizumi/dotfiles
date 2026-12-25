#!/usr/bin/env bash
# Adds a phone to Mizu from any 3D model of one: a GLB from an AI generator (Meshy, Tripo, Hunyuan3D, ...), Sketchfab
# or your own. It then shows up in Settings > Quick > Phone model. Needs Blender; nothing is uploaded.
#
# Usage: add-phone.sh <model.glb|gltf|obj|fbx|stl|usdz> <id> [name="..."] [up=z] [front=-y] [display=420,917,30] ...
#   The options are explained at the top of import_phone.py. If the phone shows its back or lies down, try another
#   front= / up=. Name objects key_power, key_volume and key_slider in the model to make them move.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if (( $# < 2 )); then
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
model=$1 id=$2
shift 2
[[ -r "$model" ]] || { echo "add-phone: cannot read $model" >&2; exit 1; }
[[ "$id" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "add-phone: the id may only have a-z, 0-9 and -" >&2; exit 1; }
command -v blender >/dev/null || { echo "add-phone: Blender is not installed" >&2; exit 1; }

target="${XDG_DATA_HOME:-$HOME/.local/share}/mizu/phones/$id"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if ! blender -b --factory-startup -P "$here/import_phone.py" -- "$model" "$work/phone" "$@" >"$work/log" 2>&1 \
  || [[ ! -s "$work/phone/phone.json" ]]; then
  grep -E 'import_phone:|Error' "$work/log" >&2 || tail -5 "$work/log" >&2
  exit 1
fi
grep '^OK' "$work/log"
if [[ -e "$target" ]]; then
  [[ -f "$target/phone.json" ]] || { echo "add-phone: $target exists and is not a phone" >&2; exit 1; }
  rm -r "$target"
fi
mkdir -p "$(dirname "$target")"
cp -R "$work/phone" "$target"
echo "Added to $target. Choose it in Settings > Quick > Phone model."
