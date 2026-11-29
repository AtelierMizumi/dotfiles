#!/usr/bin/env bash
# Tests for scripts/p5r-launch: single-instance launcher for Persona 5 Royal (Steam shortcut appid 2942264002).
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
LAUNCHER="$ROOT/scripts/p5r-launch"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/p5r-launch-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

fail() { echo "  assertion failed: $*" >&2; return 1; }

# A fake launch command that records its argv and the compat env it received.
make_fake_launch() {
  cat >"$WORK/fake-launch" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" >"$WORK/launch-args"
printf 'STEAM_COMPAT_DATA_PATH=%s\n' "\${STEAM_COMPAT_DATA_PATH:-}" >"$WORK/launch-env"
printf 'PROTON_DISABLE_LSTEAMCLIENT=%s\n' "\${PROTON_DISABLE_LSTEAMCLIENT:-}" >>"$WORK/launch-env"
EOF
  chmod +x "$WORK/fake-launch"
}

t_launcher_exists_and_is_executable() {
  [[ -x "$LAUNCHER" ]] || fail "scripts/p5r-launch is missing or not executable"
}

t_starts_game_when_not_running() {
  make_fake_launch
  rm -f "$WORK/launch-args" "$WORK/launch-env"
  P5R_RUNNING_PATTERN="p5r-test-not-running-$$" \
  P5R_LAUNCH_CMD="$WORK/fake-launch" \
  P5R_COMPAT_DATA="/tmp/fake-compatdata" \
    timeout 10 "$LAUNCHER" --sentinel >/dev/null 2>&1 || fail "launcher exited non-zero when game was not running"
  [[ -f "$WORK/launch-args" ]] || fail "launch command was not run when the game was not running"
  grep -qx -- '--sentinel' "$WORK/launch-args" || fail "launch command did not receive launcher arguments"
  grep -qx 'STEAM_COMPAT_DATA_PATH=/tmp/fake-compatdata' "$WORK/launch-env" || fail "compat data path not exported to the launch command"
  grep -qx 'PROTON_DISABLE_LSTEAMCLIENT=1' "$WORK/launch-env" || fail "PROTON_DISABLE_LSTEAMCLIENT=1 not set for the launch command"
}

t_does_not_start_second_instance_and_waits() {
  make_fake_launch
  rm -f "$WORK/launch-args" "$WORK/launch-env"
  local tag="p5r-test-running-$$"
  # A stand-in for the running game: a process whose command line carries the pattern.
  bash -c "exec -a '$tag' sleep 3" &
  local game_pid=$!
  local start end
  start=$(date +%s)
  P5R_RUNNING_PATTERN="$tag" \
  P5R_POLL_SECONDS=0.2 \
  P5R_LAUNCH_CMD="$WORK/fake-launch" \
    timeout 15 "$LAUNCHER" >/dev/null 2>&1
  local rc=$?
  end=$(date +%s)
  wait "$game_pid" 2>/dev/null
  [[ ! -f "$WORK/launch-args" ]] || fail "launcher started a second game instance while one was running"
  [[ $rc -eq 0 ]] || fail "launcher exited with $rc instead of staying alive until the running game exited"
  (( end - start >= 2 )) || fail "launcher returned before the running game exited (kept Steam session too short)"
}

passed=0
failed=0
for name in $(compgen -A function | grep '^t_' | sort); do
  if ("$name"); then
    echo "PASS ${name#t_}"
    passed=$((passed + 1))
  else
    echo "FAIL ${name#t_}"
    failed=$((failed + 1))
  fi
done
echo "RESULT passed=$passed failed=$failed"
[[ $failed -eq 0 ]]
