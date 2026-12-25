#!/usr/bin/env bash
# Tries this checkout's Mizu on the real desktop in place of the running one, without installing anything. The usual
# shell comes back when this ends: press Ctrl+C here, or wait for the time limit.
#
# Usage: try-shell.sh [seconds]      (default: until Ctrl+C)
#   It works on a copy of your Mizu settings, so nothing you change while trying is kept.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
config="$here/quickshell/.config/quickshell/mizu"
start="${MIZU_SHELL_START:-$HOME/.config/niri/scripts/shell-start}"
limit=${1:-0}
[[ "$limit" =~ ^[0-9]+$ ]] || { echo "usage: try-shell.sh [seconds]" >&2; exit 2; }
[[ -n "${NIRI_SOCKET:-}" ]] || { echo "try-shell: run this inside the niri session" >&2; exit 1; }
[[ -x "$start" ]] || { echo "try-shell: $start is missing, so the usual shell could not be brought back" >&2; exit 1; }

command -v bwrap >/dev/null || { echo "try-shell: bubblewrap (bwrap) is not installed" >&2; exit 1; }
real=$(readlink -e "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell") || { echo "try-shell: Mizu is not installed" >&2; exit 1; }

work=$(mktemp -d)
mkdir -p "$real/mizu-user"
cp -R "$real/mizu-user" "$work/mizu-user"

trial=0
finish() {
  trap - EXIT INT TERM
  if (( trial )); then
    kill "$trial" 2>/dev/null || true
    wait "$trial" 2>/dev/null || true
  fi
  rm -rf "$work"
  echo "try-shell: bringing the usual shell back"
  niri msg action spawn -- "$start" >/dev/null
}

# Every Mizu that runs, by the name of its folder: one started with `qs -p <worktree>` does not answer to `qs -c mizu`.
# Asked to quit like this it ends well, so its shell-start ends too and does not bring it back.
running() { qs list --all --json 2>/dev/null | jq -r '.[]? | select(.config_path | endswith("/quickshell/mizu/shell.qml")) | .pid'; }
for pid in $(running); do
  qs kill --pid "$pid" >/dev/null 2>&1 || true
done
trap finish EXIT
trap 'exit 0' INT TERM
for _ in {1..50}; do                                     # two at once would draw every bar and widget twice
  [[ -n "$(running)" ]] || break
  sleep 0.1
done
[[ -z "$(running)" ]] || { echo "try-shell: another Mizu does not quit: $(running | tr '\n' ' ')" >&2; exit 1; }
sleep 0.5
# Only for this one process the installed Mizu's folder shows this checkout's. Its path stays the same, so the key binds
# (qs -c mizu ipc ...) reach it.
env LC_TIME=ja_JP.UTF-8 QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-kde}" bwrap --dev-bind / / --die-with-parent \
  --bind "$config" "$real/mizu" --bind "$work/mizu-user" "$real/mizu-user" qs -c mizu &
trial=$!
echo "try-shell: this is $(git -C "$here" branch --show-current 2>/dev/null || echo "this checkout"). Ctrl+C brings the usual shell back."
if (( limit > 0 )); then
  sleep "$limit" &
  wait -n "$trial" "$!" || true
else
  wait "$trial" || true
fi
