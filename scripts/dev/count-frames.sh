#!/usr/bin/env bash
# How often does the shell redraw, and what makes it? Starts the nested shell, plays silent music and counts the frames it
# draws per second in one state after another. Frames do not depend on the graphics card or on what else runs, CPU time
# does. Draws on the CPU, so a game can go on running.
#   count-frames.sh [seconds per state]
set -euo pipefail

SECONDS_EACH=${1:-6}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
work=$(mktemp -d)
export MIZU_DEV_STATE="$work/state" LIBGL_ALWAYS_SOFTWARE=1 MIZU_SPECTRUM_DEMO=1 QT_LOGGING_RULES="qt.scenegraph.time.renderloop.debug=true"
nested() { bash "$HERE/nested-shell.sh" "$@"; }
call() { nested ipc call "$@" >/dev/null 2>&1 || echo "  (ipc $* failed)" >&2; }
trap '[[ -z "${COUNT_LOG:-}" ]] || cp "$work/state/qs.log" "$COUNT_LOG"; nested stop || true; rm -rf -- "$work"' EXIT

count() {
  local name=$1 from to
  sleep 2
  from=$(wc -l <"$work/state/qs.log")
  sleep "$SECONDS_EACH"
  to=$(wc -l <"$work/state/qs.log")
  sed -n "$((from + 1)),${to}p" "$work/state/qs.log" | { grep -i 'frame rendered' || true; } | { grep -oE 'window 0x[0-9a-f]+' || true; } | sort | uniq -c | sort -rn |
    awk -v s="$SECONDS_EACH" -v n="$name" '{t += $1; if ($1 / s >= 0.5) d = d sprintf(" %.0f", $1 / s)} END {printf "%-46s %5.0f frames/s  per window:%s\n", n, t / s, d}'
}

nested start "$SHELL_DIR" >/dev/null
sleep 12        # the wallpaper, the palette and the first weather are in by then
call barstyle set fluid
count "nothing playing"
call clock hide
count "nothing playing, no clock"
nested player
count "music: bar with its dots"
call options set bar.media false
count "music: bar without the song"
call lyrics toggle            # `show` would be taken by qs itself
count "music: that and the lyrics"
[[ -z "${COUNT_SHOT:-}" ]] || cp "$(nested shot lyrics)" "$COUNT_SHOT"
