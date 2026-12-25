#!/usr/bin/env bash
# Rebuilds assets/phones/oneplus-13 from its Blender script. Usage: build-oneplus13.sh [where to keep the GLB]
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
out="$here/../../quickshell/.config/quickshell/mizu/assets/phones/oneplus-13"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
glb=${1:-$work/oneplus-13.glb}
blender -b --factory-startup -P "$here/make_oneplus13.py" -- "$glb" >"$work/log" 2>&1 || { tail -20 "$work/log" >&2; exit 1; }
blender -b --factory-startup -P "$here/import_phone.py" -- "$glb" "$out" "name=OnePlus 13" keep=yes display=420,917,30 glass=24.7 \
  "finish=Arctic Dawn:#ffffff,Midnight Ocean:#2b4a8c,Black Eclipse:#2a2b2e" | grep '^OK'
