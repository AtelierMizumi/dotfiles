#!/bin/sh

# Helper for CalendarCardService.qml: loads or refreshes Google Calendar events
# cached by scripts/sync/gcal-sync.py.
#
#   gcal-state.sh load   print ~/.cache/mizu/state/gcal-events.json (if present)
#   gcal-state.sh sync   run gcal-sync.py and print the resulting cache JSON

mode="$1"
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
dir="${XDG_CACHE_HOME:-$HOME/.cache}/mizu/state"
file="$dir/gcal-events.json"

case "$mode" in
    load)
        [ -f "$file" ] && cat "$file"
        exit 0
        ;;
    sync)
        python3 "$here/../sync/gcal-sync.py"
        rc=$?
        [ -f "$file" ] && cat "$file"
        exit "$rc"
        ;;
    *)
        echo "usage: $0 load|sync" >&2
        exit 2
        ;;
esac
