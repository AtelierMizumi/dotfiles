#!/bin/sh

# Helper for DecorService.qml: where the decorative widgets stand and which of them are on.
#
#   decor-state.sh save <json>   replace the remembered state with <json>
#   decor-state.sh load          print it (or nothing, if none was ever used)
#
# Lives in ~/.cache/mizu/state/decor.json. Written to a temp file and moved into place.

mode="$1"
dir="${XDG_CACHE_HOME:-$HOME/.cache}/mizu/state"
file="$dir/decor.json"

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
