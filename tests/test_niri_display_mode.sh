#!/usr/bin/env bash
# Tests for niri/.config/niri/scripts/niri-display-mode (Super+P). Each mode must drive niri with the right
# `msg output` calls, in an order that never leaves niri without an enabled output (enable the target before
# disabling the other). A fake niri on a private PATH answers `msg --json outputs` and records every call.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/niri/.config/niri/scripts/niri-display-mode"

passed=0
failed=0

fail() { echo "    assertion failed: $*" >&2; return 1; }

# make_env <outputs-json>: private PATH with a fake niri; sets TMP, CALLS.
make_env() {
  TMP=$(mktemp -d)
  local bin="$TMP/bin" tool
  mkdir -p "$bin"
  CALLS="$TMP/calls.log"
  : >"$CALLS"
  printf '%s' "$1" >"$TMP/outputs.json"
  for tool in bash jq cat; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
  cat >"$bin/niri" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$CALLS"
case "\$*" in
  "msg --json outputs") cat "$TMP/outputs.json" ;;
  *) exit 0 ;;
esac
STUB
  chmod +x "$bin/niri"
  for tool in notify-send pkill; do printf '#!/usr/bin/env bash\nexit 0\n' >"$bin/$tool"; chmod +x "$bin/$tool"; done
}

run_mode() { PATH="$TMP/bin" bash "$SCRIPT" "$1" >"$TMP/out.log" 2>&1; }

line_no() { grep -n -F -x -- "$1" "$CALLS" | head -1 | cut -d: -f1; }

TWO='{"eDP-1":{"name":"eDP-1","logical":{"x":0,"y":0,"width":1920,"height":1080}},"HDMI-A-1":{"name":"HDMI-A-1","logical":{"x":1920,"y":0,"width":1280,"height":720}}}'
ONE='{"eDP-1":{"name":"eDP-1","logical":{"x":0,"y":0,"width":1920,"height":1080}}}'

t_pc() {
  make_env "$TWO"; run_mode pc || fail "pc exited non-zero: $(cat "$TMP/out.log")" || return 1
  grep -qx 'msg output HDMI-A-1 off' "$CALLS" || fail "external not turned off: $(cat "$CALLS")" || return 1
  grep -qx 'msg output eDP-1 on' "$CALLS" || fail "internal not turned on" || return 1
}

t_extend() {
  make_env "$TWO"; run_mode extend || fail "extend exited non-zero" || return 1
  grep -qx 'msg output HDMI-A-1 on' "$CALLS" || fail "external not on" || return 1
  grep -qx 'msg output eDP-1 position set 0 0' "$CALLS" || fail "internal not at 0 0: $(cat "$CALLS")" || return 1
  grep -qx 'msg output HDMI-A-1 position set 1920 0' "$CALLS" || fail "external not right of internal: $(cat "$CALLS")" || return 1
}

t_second() {
  make_env "$TWO"; run_mode second || fail "second exited non-zero" || return 1
  local on off
  on=$(line_no 'msg output HDMI-A-1 on'); off=$(line_no 'msg output eDP-1 off')
  [[ -n $on && -n $off ]] || fail "missing on/off calls: $(cat "$CALLS")" || return 1
  ((on < off)) || fail "internal disabled before the external was enabled" || return 1
}

t_second_without_external() {
  make_env "$ONE"; run_mode second && fail "second must refuse with no external output" || true
  ! grep -q 'eDP-1 off' "$CALLS" || fail "internal was disabled with no external: $(cat "$CALLS")" || return 1
}

t_unknown() {
  make_env "$TWO"; run_mode bogus && fail "unknown mode must exit non-zero" || true
}

for t in t_pc t_extend t_second t_second_without_external t_unknown; do
  if ( "$t" ); then echo "  ok   $t"; passed=$((passed + 1)); else echo "  FAIL $t"; failed=$((failed + 1)); fi
done
echo "passed=$passed failed=$failed skipped=0"
((failed == 0))
