#!/usr/bin/env bash
# The touchpad block must turn on disable-while-typing and disable-while-trackpointing.
# niri passes `false` to libinput when these lines are missing, so libinput's own default never applies.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CONFIG="$ROOT/niri/.config/niri/config.kdl"

block=$(awk '/^    touchpad \{/{on=1} on{print} on&&/^    \}/{exit}' "$CONFIG")
[[ -n "$block" ]] || { echo 'touchpad block not found' >&2; exit 1; }

passed=0
for setting in dwt dwtp tap natural-scroll; do
  if grep -qE "^        ${setting}\$" <<<"$block"; then
    passed=$((passed + 1))
  else
    echo "touchpad setting '${setting}' is not enabled" >&2
    echo "RESULT passed=${passed} failed=1 skipped=0"
    exit 1
  fi
done
echo "RESULT passed=${passed} failed=0 skipped=0"
