#!/usr/bin/env bash
# Bake every shader of the shell (*.frag -> *.frag.qsb) and note the sources' sha256 in scripts/dev/shaders.sha256, so a
# test can tell when one was changed but not baked. Needs qsb from qt6-shadertools; MIZU_QSB names another one.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
QSB=${MIZU_QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}
[[ -x "$QSB" ]] || { echo "build-shaders.sh: no qsb (install qt6-shadertools)" >&2; exit 2; }

cd "$ROOT"
: >scripts/dev/shaders.sha256
while IFS= read -r -d '' source; do
  "$QSB" --qt6 -o "$source.qsb" "$source"
  sha256sum "$source" >>scripts/dev/shaders.sha256
  echo "baked $source"
done < <(find "quickshell/.config/quickshell/mizu/modules" -name '*.frag' -print0 | sort -z)
