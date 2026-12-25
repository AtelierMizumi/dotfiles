#!/usr/bin/env bash
# Tests for niri/.config/niri/scripts/shell-start (the supervisor that keeps the shell running).
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/niri/.config/niri/scripts/shell-start"

passed=0
failed=0

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

run_test() {
  local name="$1" output code
  output=$("$name" 2>&1)
  code=$?
  if [[ $code -eq 0 ]]; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name"
    echo "$output"
    failed=$((failed + 1))
  fi
}

# A sandbox where `qs` is a fake: its first run prints the line Qt logs when the GPU context is lost and then keeps
# running (as the real shell did: alive, but its windows no longer redraw). Later runs just stay alive.
setup_sandbox() {
  TMP=$(mktemp -d)
  mkdir -p "$TMP/bin" "$TMP/config/niri"
  echo mizu >"$TMP/config/niri/shell"
  RUNS="$TMP/runs"
  : >"$RUNS"
  cat >"$TMP/bin/qs" <<EOF
#!/usr/bin/env bash
echo run >>"$RUNS"
echo \$\$ >>"$TMP/pids"
if [[ \$(wc -l <"$RUNS") -eq 1 ]]; then
  # As Quickshell prints it, into a pipe too: padded and coloured.
  printf '\\033[33m  WARN\\033[0m: %s\\n' "QRhiGles2: Context is lost." "Graphics device lost, cleaning up scenegraph and releasing RHI" >&2
fi
exec sleep 60
EOF
  cat >"$TMP/bin/dbus-update-activation-environment" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
  cat >"$TMP/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
  chmod +x "$TMP/bin/qs" "$TMP/bin/dbus-update-activation-environment" "$TMP/bin/systemctl"
}

run_supervisor() {
  PATH="$TMP/bin:$PATH" HOME="$TMP" XDG_CONFIG_HOME="$TMP/config" MIZU_RESTART_DELAY=0 \
    timeout 4 bash "$SCRIPT" >"$TMP/out" 2>&1
  # shellcheck disable=SC2046
  [[ -f "$TMP/pids" ]] && kill $(cat "$TMP/pids") 2>/dev/null || true
}

t_restarts_the_shell_when_the_graphics_device_is_lost() {
  setup_sandbox
  trap 'rm -rf "$TMP"' EXIT
  run_supervisor
  [[ $(wc -l <"$RUNS") -ge 2 ]] || fail "shell was not restarted after 'Graphics device lost' (runs: $(wc -l <"$RUNS"))"
}

t_a_healthy_shell_is_not_restarted() {
  setup_sandbox
  trap 'rm -rf "$TMP"' EXIT
  # Same fake, but it never reports a lost device.
  sed -i 's/-eq 1/-eq 999/' "$TMP/bin/qs"
  run_supervisor
  [[ $(wc -l <"$RUNS") -eq 1 ]] || fail "healthy shell restarted (runs: $(wc -l <"$RUNS"))"
}

t_releases_mako_before_starting_mizu() {
  setup_sandbox
  trap 'rm -rf "$TMP"' EXIT
  cat >"$TMP/bin/systemctl" <<EOF
#!/usr/bin/env bash
if [[ \$* == '--user is-active --quiet mako.service' ]]; then
  exit 0
fi
if [[ \$* == '--user stop mako.service' ]]; then
  echo stopped >>"$RUNS"
fi
EOF
  chmod +x "$TMP/bin/systemctl"
  run_supervisor
  [[ $(head -n 1 "$RUNS") == stopped ]] || fail "mako kept the D-Bus name when Mizu started"
}

# The shell logs media titles ("DEBUG qml: [media] <title>"); a title must not be able to restart the shell.
t_a_media_title_cannot_trigger_a_restart() {
  setup_sandbox
  trap 'rm -rf "$TMP"' EXIT
  sed -i 's/  WARN\\033\[0m: %s/ DEBUG\\033[97m qml\\033[0m: [media] %s/' "$TMP/bin/qs"
  grep -q '\[media\]' "$TMP/bin/qs" || fail "the fake shell was not changed"
  run_supervisor
  [[ $(wc -l <"$RUNS") -eq 1 ]] || fail "a log line from QML restarted the shell (runs: $(wc -l <"$RUNS"))"
}

run_test t_restarts_the_shell_when_the_graphics_device_is_lost
run_test t_a_media_title_cannot_trigger_a_restart
run_test t_a_healthy_shell_is_not_restarted
run_test t_releases_mako_before_starting_mizu

echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
