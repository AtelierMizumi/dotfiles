#!/bin/sh

# Helper for AppSource.qml: remembers app launch counts and timestamps for
# balanced frecency sorting in the launcher.
#
#   app-usage-state.sh save <json>   replace the remembered state with <json>
#   app-usage-state.sh load          print the remembered JSON (or nothing at
#                                    all, if no apps have been launched yet)
#
# Lives in ~/.cache/mizu/state/app-usage.json — state, not data, same
# convention notes-state.sh / todo-state.sh use. Written to a temp file and
# moved into place, so a crash mid-save can't leave half a file behind.

mode="$1"
dir="${XDG_CACHE_HOME:-$HOME/.cache}/mizu/state"
file="$dir/app-usage.json"

case "$mode" in
    save)
        mkdir -p "$dir" || exit 1
        printf '%s\n' "$2" > "$file.tmp" || exit 1
        mv "$file.tmp" "$file"
        ;;
    load)
        [ -f "$file" ] && cat "$file"
        exit 0
        ;;
    *)
        echo "usage: $0 save <json>|load" >&2
        exit 2
        ;;
esac
