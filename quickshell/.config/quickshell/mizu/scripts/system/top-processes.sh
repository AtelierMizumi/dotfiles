#!/bin/sh
# For services/TopProcesses.qml.
#   top-processes.sh look                     the user's own process ids, the clock tick, and every /proc/<pid>/stat
#   top-processes.sh close <pid>:<start>...   ask these to end (TERM, never KILL), each only if it is still the same process
#                                             and the user's own. Prints how many were asked.
case "$1" in
    look)
        printf 'own '
        find /proc -maxdepth 1 -name '[0-9]*' -user "$(id -u)" -printf '%f ' 2>/dev/null
        printf '\nticks %s\n' "$(getconf CLK_TCK)"
        cat /proc/[0-9]*/stat 2>/dev/null
        exit 0
        ;;
    close)
        shift
        asked=0
        for entry in "$@"; do
            pid=${entry%%:*}
            start=${entry#*:}
            case "$pid$start" in *[!0-9]* | '') continue ;; esac
            [ "$pid" -gt 1 ] && [ -O "/proc/$pid" ] || continue
            line=$(cat "/proc/$pid/stat" 2>/dev/null) || continue
            # shellcheck disable=SC2086
            set -- ${line##*) }
            [ "${20}" = "$start" ] || continue
            kill -TERM "$pid" 2>/dev/null && asked=$((asked + 1))
        done
        echo "$asked"
        ;;
    *) exit 64 ;;
esac
