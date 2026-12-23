#!/usr/bin/env bash
# Dev harness: run a Quickshell config inside a nested niri, isolated from the current session.
#
#   nested-shell.sh start <shell dir>   start nested niri, which starts `qs -p <shell dir>`
#   nested-shell.sh shot <name>         screenshot the nested screen to <state>/shots/<name>.png and print the path
#   nested-shell.sh ipc <qs ipc args>   e.g. `ipc call quickpanel toggle` (`show` is taken by qs itself)
#   nested-shell.sh run <command...>    start a program inside the nested session
#   nested-shell.sh player              a silent music player on the nested shell's own bus (fake-player.py)
#   nested-shell.sh log [lines]         tail the shell's log (default 40)
#   nested-shell.sh status | stop
#
# The nested niri fills an off-screen display (KWin's virtual output), so it gets exactly the size asked for and nothing
# opens on the real screens:
#   MIZU_DEV_SIZE=2560x1440   size of the nested screen (default 1920x1080)
#   MIZU_DEV_WINDOW=1         open it as a window of the current session instead, to click and hover by hand. The outer
#                             niri then decides the size (half a screen by default): do not judge layout from it.
# niri has a single output when nested, so two monitors cannot be tried here.
#
# The shell sees a private HOME, private XDG directories and a private session D-Bus, so scripts of a config under test
# (theme sync, gsettings, ...) cannot reach the real files. It runs the installed quickshell, or the one staged by
# scripts/dev/stage-quickshell.sh (RICE_STAGE, default ~/.cache/rice-staging) when that directory exists: a way to try
# a newer package before installing it.
# State lives in MIZU_DEV_STATE (default ~/.cache/mizu-dev). Exit codes: 0 ok, 1 status "stopped", 2 failed, 64 usage.
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}
STATE=${MIZU_DEV_STATE:-$CACHE/mizu-dev}
STAGE=${RICE_STAGE:-$CACHE/rice-staging}

usage() {
  echo "usage: nested-shell.sh start <shell dir> | shot <name> | ipc <args...> | run <cmd...> | player | log [lines] | status | stop" >&2
  exit 64
}

die() {
  echo "nested-shell.sh: $*" >&2
  exit 2
}

nested_socket() {
  sed -n 1p "$STATE/env" 2>/dev/null
}

is_running() {
  local pid
  pid=$(cat "$STATE/niri.pid" 2>/dev/null) || return 1
  [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

# The nested socket, after checking that a nested session is running and is not the one this shell lives in.
require_session() {
  local socket
  is_running || die "the nested session is not running (start one with: nested-shell.sh start <shell dir>)"
  socket=$(nested_socket)
  [[ -n "$socket" ]] || die "the nested session has not published its socket yet"
  [[ "$socket" != "${NIRI_SOCKET:-}" ]] || die "refusing to drive the outer session: the socket in $STATE/env is this session's own"
  printf '%s\n' "$socket"
}

# The nested screen's size as WxH; empty while niri is not answering.
nested_size() {
  NIRI_SOCKET=$(nested_socket) "${MIZU_DEV_NIRI:-niri}" msg --json outputs 2>/dev/null |
    jq -r 'first(.[]) | .logical | "\(.width)x\(.height)"' 2>/dev/null
}

# The command that shows niri on an off-screen KWin of $1 x $2, left in NIRI_COMMAND. KWin gets its own HOME and D-Bus:
# it writes kwinrc, kwinoutputconfig.json and kglobalshortcutsrc at startup, and Plasma's real ones must not change.
off_screen_command() {
  local home="$STATE/kwin-home" mesa=${MIZU_DEV_MESA_EGL:-/usr/share/glvnd/egl_vendor.d/50_mesa.json}
  mkdir -p "$home/.config" "$home/.cache" "$home/.local/share" "$home/.local/state"
  # niri's window opens at 1280x800; the rule makes it cover the output.
  cat >"$home/.config/kwinrulesrc" <<'RULES'
[General]
count=1
rules=1

[1]
Description=nested niri covers the output
wmclass=niri
wmclassmatch=2
fullscreen=true
fullscreenrule=2
RULES
  # Stay on the integrated GPU, where the real desktop runs. On this laptop the NVIDIA card's 4 GB belongs to games: a test
  # session there ran it out of memory in the middle of one (2026-12-22).
  local -a driver=()
  [[ -f "$mesa" ]] && driver=(__EGL_VENDOR_LIBRARY_FILENAMES="$mesa" __GLX_VENDOR_LIBRARY_NAME=mesa DRI_PRIME=0)
  NIRI_COMMAND=(
    env -u WAYLAND_DISPLAY -u DISPLAY HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_CACHE_HOME="$home/.cache"
    XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state"
    "${driver[@]}"
    dbus-run-session -- kwin_wayland --virtual --width "$1" --height "$2" --socket "mizu-dev-$$"
    --no-lockscreen --no-global-shortcuts --exit-with-session "niri -c \"$HERE/nested-niri.kdl\""
  )
}

# The quickshell to run: the one staged by stage-quickshell.sh when there is one (a way to test before installing
# anything), otherwise the installed one.
qs_binary() {
  if [[ -x "$STAGE/root/usr/bin/quickshell" ]]; then
    echo "$STAGE/root/usr/bin/quickshell"
  else
    command -v quickshell || true
  fi
}

# Private HOME and D-Bus, then quickshell. Called by the nested niri, not by people.
run_qs() {
  local sandbox="$STATE/sandbox-home" font qs_bin
  qs_bin=$(qs_binary)
  [[ -n "$qs_bin" ]] || die "no quickshell: install it (pacman -S quickshell) or stage it with scripts/dev/stage-quickshell.sh"
  mkdir -p "$sandbox/.config" "$sandbox/.local/state" "$sandbox/.local/share/fonts" "$sandbox/.cache"
  for font in "$STAGE"/root/usr/share/fonts/*/*aterial*ymbols*Rounded*; do
    [[ -f "$font" ]] && cp -n "$font" "$sandbox/.local/share/fonts/"
  done
  export HOME="$sandbox" XDG_CONFIG_HOME="$sandbox/.config" XDG_STATE_HOME="$sandbox/.local/state" \
    XDG_DATA_HOME="$sandbox/.local/share" XDG_CACHE_HOME="$sandbox/.cache"
  # The shell keeps small runtime state (Keep Awake) in a tmpfs dir: its own, not the real session's.
  mkdir -p "$STATE/runtime"
  export MIZU_RUNTIME_DIR="$STATE/runtime"
  if [[ "$qs_bin" == "$STAGE/root/usr/bin/quickshell" ]]; then
    export LD_LIBRARY_PATH="$STAGE/root/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export QML_IMPORT_PATH="$STAGE/root/usr/lib/qt6/qml${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
    export QML2_IMPORT_PATH="$QML_IMPORT_PATH"
  fi
  exec dbus-run-session -- "$qs_bin" "$@"
}

start() {
  local shell_dir size=${MIZU_DEV_SIZE:-1920x1080} window=${MIZU_DEV_WINDOW:-} actual=""
  local -a NIRI_COMMAND=(niri -c "$HERE/nested-niri.kdl")
  [[ $# -eq 1 ]] || usage
  [[ "$size" =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] || usage
  shell_dir=$(realpath -- "$1" 2>/dev/null) && [[ -d "$shell_dir" ]] || die "no such shell directory: $1"
  [[ -f "$shell_dir/shell.qml" ]] || die "no shell.qml in $shell_dir"
  is_running && die "a nested session is already running (stop it first)"
  if [[ -z "$window" ]]; then
    command -v kwin_wayland >/dev/null ||
      die "no kwin_wayland for the off-screen display: install kwin, or set MIZU_DEV_WINDOW=1 for a (smaller) window"
    off_screen_command "${size%x*}" "${size#*x}"
  fi
  mkdir -p "$STATE/shots"
  rm -f "$STATE/env" "$STATE/qs.log" "$STATE/niri.log"
  printf '%s\n' "$shell_dir" >"$STATE/shell_dir"
  NESTED_STATE="$STATE" NESTED_HERE="$HERE" NESTED_SHELL_DIR="$shell_dir" RICE_STAGE="$STAGE" MIZU_DEV_STATE="$STATE" \
    env -u NIRI_SOCKET setsid "${NIRI_COMMAND[@]}" >"$STATE/niri.log" 2>&1 &
  echo $! >"$STATE/niri.pid"
  local _
  for _ in $(seq 60); do
    [[ -s "$STATE/env" ]] && break
    is_running || die "the nested niri exited: $(tail -3 "$STATE/niri.log" | tr '\n' ' ')"
    sleep 0.25
  done
  [[ -s "$STATE/env" ]] || die "the nested niri did not publish its socket"
  # The socket is up before KWin has resized niri's window: wait for the size, and never go on with a wrong one.
  for _ in $(seq 20); do
    actual=$(nested_size)
    [[ -n "$actual" && (-n "$window" || "$actual" == "$size") ]] && break
    sleep 0.25
  done
  if [[ -z "$window" && "$actual" != "$size" ]]; then
    stop
    die "the nested screen is ${actual:-unknown}, not $size"
  fi
  echo "nested niri up at ${actual:-an unknown size} (socket $(nested_socket)); log: $STATE/qs.log"
}

stop() {
  local socket pid
  if is_running; then
    socket=$(nested_socket)
    if [[ -n "$socket" && "$socket" != "${NIRI_SOCKET:-}" ]]; then
      NIRI_SOCKET="$socket" niri msg action quit --skip-confirmation >/dev/null 2>&1
      sleep 1
    fi
    pid=$(cat "$STATE/niri.pid")
    # setsid made the session a process group of its own; the group outlives its leader when a program ignores the quit.
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] && kill -- "-$pid" 2>/dev/null
  fi
  rm -f "$STATE/niri.pid" "$STATE/env"
  return 0
}

case "${1:-}" in
  start) shift; start "$@" ;;
  stop) stop ;;
  status)
    if is_running; then echo "running (socket $(nested_socket))"; else echo "stopped"; exit 1; fi
    ;;
  shot)
    [[ $# -eq 2 ]] || usage
    socket=$(require_session) || exit 2
    mkdir -p "$STATE/shots"
    NIRI_SOCKET="$socket" niri msg action screenshot-screen --write-to-disk true --path "$STATE/shots/$2.png" >/dev/null ||
      die "the screenshot failed"
    sleep 0.7
    echo "$STATE/shots/$2.png"
    ;;
  ipc)
    shift
    [[ $# -ge 1 ]] || usage
    require_session >/dev/null || exit 2
    shell_dir=$(cat "$STATE/shell_dir")
    # After a hot reload Quickshell 0.3.2 no longer lists the instance under its shell path, so `-p <dir> ipc` finds
    # "no running instances"; the process id still works.
    shell_pid=$(pgrep -n -f "^$(qs_binary) -p $shell_dir\$") || die "the shell is not running (see: nested-shell.sh log)"
    MIZU_DEV_STATE="$STATE" run_qs ipc --pid "$shell_pid" "$@"
    ;;
  run)
    shift
    [[ $# -ge 1 ]] || usage
    socket=$(require_session) || exit 2
    NIRI_SOCKET="$socket" niri msg action spawn -- "$@"
    ;;
  player)
    [[ $# -eq 1 ]] || usage
    require_session >/dev/null || exit 2
    shell_dir=$(cat "$STATE/shell_dir")
    shell_pid=$(pgrep -n -f "^$(qs_binary) -p $shell_dir\$") || die "the shell is not running (see: nested-shell.sh log)"
    # The shell has a bus of its own: the player must be on that one, and must never be on the real session's.
    bus=$(tr '\0' '\n' <"/proc/$shell_pid/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')
    [[ -n "$bus" && "$bus" != "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || die "the nested shell has no bus of its own"
    mkdir -p "$STATE/music"
    DBUS_SESSION_BUS_ADDRESS="$bus" setsid python3 -B "$HERE/fake-player.py" "$STATE/music" >"$STATE/player.log" 2>&1 &
    sleep 1
    grep -q playing "$STATE/player.log" || die "the player did not start: $(tail -2 "$STATE/player.log")"
    ;;
  log)
    require_session >/dev/null || exit 2
    tail -n "${2:-40}" "$STATE/qs.log"
    ;;
  _qs)
    shift
    run_qs "$@"
    ;;
  *) usage ;;
esac
