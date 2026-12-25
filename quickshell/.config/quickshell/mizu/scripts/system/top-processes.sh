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
        printf 'cores %s\n' "$(nproc 2>/dev/null || echo 1)"
        printf 'pagesize %s\n' "$(getconf PAGESIZE 2>/dev/null || echo 4096)"
        cputemp=""
        for d in /sys/class/hwmon/hwmon*; do
            [ -r "$d/name" ] && [ -r "$d/temp1_input" ] || continue
            case "$(cat "$d/name" 2>/dev/null)" in
                coretemp|k10temp|zenpower) cputemp=$(cat "$d/temp1_input" 2>/dev/null); break ;;
            esac
        done
        if [ -z "$cputemp" ]; then
            for z in /sys/class/thermal/thermal_zone*; do
                [ -r "$z/type" ] && [ -r "$z/temp" ] || continue
                case "$(cat "$z/type" 2>/dev/null)" in
                    x86_pkg_temp|TCPU) cputemp=$(cat "$z/temp" 2>/dev/null); break ;;
                esac
            done
        fi
        [ -n "$cputemp" ] && printf 'cputemp %s\n' "$cputemp"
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
