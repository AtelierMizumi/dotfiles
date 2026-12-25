#!/usr/bin/env bash
# The phone in the nested shell, with stand-ins for every program its buttons switch and a finger to press them.
#   phone-lab.sh start [wallpaper]     (then nested-shell.sh with the same MIZU_DEV_STATE, or the shortcuts below)
#   phone-lab.sh ipc|shot|run|player|log|stop ...
#   phone-lab.sh set <name> <value>    a value of the stand-in computer, see fake-tools.sh
#   phone-lab.sh calls                 what the stand-ins were asked to change
# MIZU_DEV_STATE says where it lives (required). LAB_SETTINGS is a settings.json for the shell's own home. The palette
# (~/.cache/mizu/tokens.json) is copied in, so the glass has the colours of the desktop.
# PowerProfiles goes over the system bus and has no stand-in: do not press the power profiles here.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SHELL_DIR=$(cd "$HERE/../../quickshell/.config/quickshell/mizu" && pwd)
: "${MIZU_DEV_STATE:?set MIZU_DEV_STATE to a directory of your own}"
# The size of the test screen is asked of the real niri, not of its stand-in.
nested() { MIZU_DEV_NIRI=/usr/bin/niri bash "$HERE/nested-shell.sh" "$@"; }

case "${1:-}" in
  start)
    rm -rf -- "${MIZU_DEV_STATE:?}/root" "$MIZU_DEV_STATE/sandbox-home" "$MIZU_DEV_STATE/fake"
    root="$MIZU_DEV_STATE/root" home="$MIZU_DEV_STATE/sandbox-home"
    mkdir -p "$root" "$home/.cache/mizu" "$home/.config/quickshell/mizu-user" "$home/.config/systemd/user"
    bash "$HERE/fake-tools.sh" "$MIZU_DEV_STATE/fake"
    cp -R "$MIZU_DEV_STATE/fake/home/." "$home/"
    : >"$home/.config/systemd/user/mizu-l2d-wall.service"
    if [[ -f "$HOME/.cache/mizu/tokens.json" ]]; then cp "$HOME/.cache/mizu/tokens.json" "$home/.cache/mizu/"; fi
    if [[ -n "${LAB_SETTINGS:-}" ]]; then cp "$LAB_SETTINGS" "$home/.config/quickshell/mizu-user/settings.json"; fi
    for part in "$SHELL_DIR"/*; do [[ "$(basename "$part")" == shell.qml ]] || ln -s "$part" "$root/"; done
    cp "$HERE/phone-lab/PhoneLab.qml" "$root/"
    sed 's/^    \/\/ Session lockscreen$/    PhoneLab { phone: shellRoot.thePhone }\n\n&/' "$SHELL_DIR/shell.qml" >"$root/shell.qml"
    grep -q PhoneLab "$root/shell.qml" || { echo "phone-lab.sh: shell.qml has no place for the finger any more" >&2; exit 2; }
    PATH="$MIZU_DEV_STATE/fake/bin:$PATH" nested start "$root"
    if [[ -n "${2:-}" ]]; then sleep 3; nested ipc call mizu wallpaper "$(realpath -- "$2")"; fi
    ;;
  set) printf '%s\n' "$3" >"$MIZU_DEV_STATE/fake/state/$2" ;;
  calls) cat "$MIZU_DEV_STATE/fake/state/log" ;;
  ipc | shot | run | player | log | stop | status) nested "$@" ;;
  *) sed -n '2,7p' "$0" >&2; exit 64 ;;
esac
