#!/usr/bin/env bash
# The login session "Niri (OnePlus 13)" (scripts/session): it changes nothing of the plain one, and falls back to it.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pass=0 fail=0
check() { if [[ "$2" == "$3" ]]; then pass=$((pass + 1)); echo "PASS $1"; else fail=$((fail + 1)); echo "FAIL $1: got '$2', want '$3'"; fi; }
box=$(mktemp -d)
trap 'rm -rf "$box"' EXIT
mkdir -p "$box/bin" "$box/c/niri/scripts" "$box/c/quickshell/mizu"
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\necho "session ${NIRI_CONFIG:-plain}"\n' >"$box/bin/niri-session"
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\nexit "${NIRI_BAD:-0}"\n' >"$box/bin/niri"
printf '#!/usr/bin/env bash\necho "$*" >>"%s/systemctl"\n' "$box" >"$box/bin/systemctl"
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\n[[ -z "${NO_BWRAP:-}" ]] || exit 1\n[[ "$4" == true ]] || echo "bwrap $*"\n' >"$box/bin/bwrap"
printf '#!/usr/bin/env bash\necho usual shell\n' >"$box/c/niri/scripts/shell-start"
chmod +x "$box"/bin/* "$box/c/niri/scripts/shell-start"
cp "$root/niri/.config/niri/config.kdl" "$box/c/niri/config.kdl"
run() { env PATH="$box/bin:$PATH" XDG_CONFIG_HOME="$box/c" "$@" 2>/dev/null; }
session="$root/scripts/session/niri-oneplus-session" start="$root/scripts/session/oneplus-start"

check "the session uses the adapted config" "$(run "$session")" "session $box/c/niri/oneplus.kdl"
check "only the shell line differs" "$(diff "$box/c/niri/config.kdl" <(tail -n +2 "$box/c/niri/oneplus.kdl") | grep -c '^[<>]')" 2
check "it starts this checkout's shell" "$(grep -c "^spawn-at-startup \"$start\"" "$box/c/niri/oneplus.kdl")" 1
check "a config niri refuses means the plain session" "$(NIRI_BAD=1 run "$session")" "session plain"
sed -i '/shell-start"/d' "$box/c/niri/config.kdl"
check "a config without the shell line means the plain session" "$(run "$session")" "session plain"
out=$(run "$start")
check "the shell is supervised by shell-start" "$(grep -c "$root/niri/.config/niri/scripts/shell-start\$" <<<"$out")" 1
check "shown where the installed one is" "$(grep -c -- "--bind $root/quickshell/.config/quickshell/mizu $box/c/quickshell/mizu " <<<"$out")" 1
check "the next session is not affected" "$(tail -1 "$box/systemctl")" "--user unset-environment NIRI_CONFIG"
check "without bubblewrap the usual shell starts" "$(NO_BWRAP=1 run "$start")" "usual shell"
state_dir="$box/state"
NO_BWRAP=1 XDG_STATE_HOME="$state_dir" run "$start" >/dev/null
check "oneplus-start logs to XDG_STATE_HOME/mizu/oneplus-start.log" "$([[ -s "$state_dir/mizu/oneplus-start.log" ]] && echo yes || echo no)" "yes"
desktop="$root/scripts/session/niri-oneplus.desktop"
installer="$root/scripts/session/install-session.sh"
check "desktop entry avoids TryExec under /home" "$(grep -c '^TryExec=/home/' "$desktop" || true)" 0
dry=$(bash "$installer" --dry-run 2>/dev/null || true)
check "installer dry-run targets /usr/local/share/wayland-sessions" "$(grep -c '/usr/local/share/wayland-sessions/niri-oneplus.desktop' <<<"$dry" || true)" 1
uninst=$(bash "$installer" --dry-run --uninstall 2>/dev/null || true)
check "installer dry-run uninstall targets installed entry" "$(grep -c '/usr/local/share/wayland-sessions/niri-oneplus.desktop' <<<"$uninst" || true)" 1
echo "RESULT passed=$pass failed=$fail skipped=0"
[[ $fail -eq 0 ]]
