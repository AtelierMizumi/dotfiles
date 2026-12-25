#!/bin/sh

# What the phone remembers for itself: the VPN used last and until when it keeps quiet (services/VpnService.qml,
# services/QuietTimer.qml).
#   phone-state.sh save <vpn|quiet> <value>
#   phone-state.sh load <vpn|quiet>

dir="${XDG_CACHE_HOME:-$HOME/.cache}/mizu/state"
case "$2" in vpn | quiet) file="$dir/phone-$2" ;; *) echo "usage: $0 save|load vpn|quiet [value]" >&2; exit 2 ;; esac

case "$1" in
    save) mkdir -p "$dir" && printf '%s\n' "$3" >"$file.tmp" && mv "$file.tmp" "$file" ;;
    load) [ -f "$file" ] && cat "$file"; exit 0 ;;
    *) echo "usage: $0 save|load vpn|quiet [value]" >&2; exit 2 ;;
esac
