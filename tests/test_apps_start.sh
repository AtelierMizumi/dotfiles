#!/usr/bin/env bash
# Tests for niri/.config/niri/scripts/apps-start: the apps launch in the order browser -> coding -> entertainment, a
# missing app is skipped without blocking the rest, Waydroid's UI starts only when its container and session run,
# Antigravity moves to the coding workspace only on a single monitor, and the script ends on the browser workspace.
# PATH holds only fake binaries and symlinks to the few tools the script needs, so a real app installed on this
# machine cannot leak into a test. Launches are checked in apps-start's own log, which is written before each launch;
# niri and waydroid calls are checked in $CALLS, which the fakes write synchronously.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/niri/.config/niri/scripts/apps-start"
BASH_BIN=$(command -v bash)

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

# Builds fake binaries in a temporary PATH and runs apps-start once. Inputs, all optional environment variables:
#   FAKE_OUTPUTS (default 2)       number of outputs niri reports
#   FAKE_WINDOW                    id of an Antigravity window niri reports; empty means no window
#   FAKE_CONTAINER / FAKE_SESSION  Waydroid status (default STOPPED)
#   MISSING_APPS                   space-separated app names to leave out of PATH
# Outputs: CALLS (niri and waydroid calls, one per line), LOG (apps-start's log), CODE (exit code).
run_apps_start() {
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  local bin="$TMP/bin" state="$TMP/state" app tool
  mkdir -p "$bin" "$state"
  CALLS="$TMP/calls.log"
  : >"$CALLS"
  LOG="$state/niri/apps-start.log"

  local alas="$TMP/ALAS with spaces"
  mkdir -p "$alas"
  [[ ${MISSING_COMPOSE:-0} == 1 ]] || printf 'services: {}\n' >"$alas/docker-compose.yml"
  for tool in bash jq grep sleep seq mkdir cat dirname; do
    ln -s "$(command -v "$tool")" "$bin/$tool"
  done
  for app in zen-browser missioncenter code antigravity zcode ctdozlite steam ghostty; do
    [[ " ${MISSING_APPS:-} " == *" $app "* ]] && continue
    printf '#!/usr/bin/env bash\nexit 0\n' >"$bin/$app"
    chmod +x "$bin/$app"
  done
  # Discord Phoenix runs from $HOME, so give the script a fake HOME: never launch the real client.
  HOME_DIR="$TMP/home"
  mkdir -p "$HOME_DIR/.local/share/sunbird"
  if [[ " ${MISSING_APPS:-} " != *" discord-phoenix "* ]]; then
    printf '#!/usr/bin/env bash\nexit 0\n' >"$HOME_DIR/.local/share/sunbird/sunbird"
    chmod +x "$HOME_DIR/.local/share/sunbird/sunbird"
  fi
  if [[ "${WITH_OBSIDIAN_PRISM:-0}" == "1" ]]; then
    mkdir -p "$HOME_DIR/.gemini/config/plugins/obsidian-prism"
    printf '{"name":"obsidian-prism"}\n' >"$HOME_DIR/.gemini/config/plugins/obsidian-prism/plugin.json"
  fi

  cat >"$bin/niri" <<'EOF'
#!/usr/bin/env bash
echo "niri $*" >>"$FAKE_CALLS"
if [[ "$1 $2" == "msg outputs" ]]; then
  for ((i = 1; i <= FAKE_OUTPUTS; i++)); do echo "Output \"OUT$i\" (fake)"; done
elif [[ "$1 $2 $3" == "msg --json outputs" ]]; then
  if [[ -n "${FAKE_OUTPUTS_JSON:-}" ]]; then
    echo "$FAKE_OUTPUTS_JSON"
  elif (( FAKE_OUTPUTS >= 2 )); then
    echo '{"eDP-1":{"name":"eDP-1","logical":{"width":1920}},"HDMI-A-1":{"name":"HDMI-A-1","logical":{"width":1920}}}'
  else
    echo '{"eDP-1":{"name":"eDP-1","logical":{"width":1920}}}'
  fi
elif [[ "$1 $2 $3" == "msg --json windows" ]]; then
  if [[ -n "$FAKE_WINDOW" ]]; then
    echo "[{\"id\": $FAKE_WINDOW, \"app_id\": \"antigravity\"}]"
  else
    echo "[]"
  fi
fi
exit 0
EOF
  if [[ ${MISSING_WAYDROID:-0} != 1 ]]; then
    cat >"$bin/waydroid" <<'EOF'
#!/usr/bin/env bash
echo "waydroid $*" >>"$FAKE_CALLS"
if [[ "$1" == "status" ]]; then
  if [[ "$FAKE_SESSION" == RUNNING || -f "$FAKE_CALLS.session" ]]; then
    printf 'Session:\tRUNNING\nContainer:\t%s\n' "${FAKE_CONTAINER_AFTER_SESSION:-$FAKE_CONTAINER}"
  else
    printf 'Session:\tSTOPPED\nVendor type:\tMAINLINE\n'
  fi
elif [[ "$*" == 'session start' && ${FAKE_START_SESSION:-0} == 1 ]]; then
  : >"$FAKE_CALLS.session"
fi
exit 0
EOF
    chmod +x "$bin/waydroid"
  fi
  cat >"$bin/systemctl" <<'EOF'
#!/usr/bin/env bash
echo "systemctl $*" >>"$FAKE_CALLS"
if [[ "$*" == 'is-active --quiet waydroid-container.service' ]]; then
  [[ ${FAKE_SERVICE_READY:-0} == 1 ]]
  exit $?
fi
exit 0
EOF
  cat >"$bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "docker $*" >>"$FAKE_CALLS"
exit 0
EOF
  chmod +x "$bin/niri" "$bin/systemctl" "$bin/docker"

  export FAKE_CALLS="$CALLS"
  export FAKE_OUTPUTS="${FAKE_OUTPUTS:-2}" FAKE_WINDOW="${FAKE_WINDOW:-}"
  export FAKE_CONTAINER="${FAKE_CONTAINER:-STOPPED}" FAKE_SESSION="${FAKE_SESSION:-STOPPED}"
  export WAYDROID_WAIT_SECONDS="${WAYDROID_WAIT_SECONDS:-0}"
  export WAYDROID_SESSION_WAIT_SECONDS="${WAYDROID_SESSION_WAIT_SECONDS:-0}"
  HOME="$HOME_DIR" PATH="$bin" XDG_STATE_HOME="$state" ALAS_DIR="$alas" "$BASH_BIN" "$SCRIPT" >/dev/null 2>&1
  CODE=$?
  # Without this, a script that dies before its first log line would make the negative checks pass vacuously.
  [[ -f "$LOG" ]] || fail "apps-start wrote no log (exit $CODE)"
}

# Prints the app names in the order apps-start launched them.
started_apps() {
  sed -n 's/^apps-start: \([^:]*\): starting .*/\1/p' "$LOG" | tr '\n' ' '
}

t_script_exists_and_is_executable() {
  [[ -x "$SCRIPT" ]] || fail "$SCRIPT is missing or not executable"
}

t_apps_launch_in_browser_coding_entertainment_order() {
  run_apps_start
  [[ $CODE -eq 0 ]] || fail "exit code $CODE"
  [[ "$(started_apps)" == "zen-browser missioncenter code antigravity zcode discord-phoenix ctdozlite steam ghostty-agy-swap ghostty-fish " ]] ||
    fail "launch order was '$(started_apps)'"
  grep -q 'apps-start: ctdozlite: starting ctdozlite --gui' "$LOG" || fail "ctdozlite was not started with --gui"
  grep -q 'apps-start: ghostty-agy-swap: starting ghostty .*agy-swap' "$LOG" || fail "ghostty-agy-swap did not run agy-swap"
  ! grep -q 'apps-start: zalo:' "$LOG" || fail "legacy zalo electron is still started"
}

t_missing_app_is_skipped_and_the_rest_still_start() {
  export MISSING_APPS=discord-phoenix
  run_apps_start
  [[ $CODE -eq 0 ]] || fail "exit code $CODE"
  grep -qxF "apps-start: discord-phoenix: $HOME_DIR/.local/share/sunbird/sunbird not found, skipped" "$LOG" ||
    fail "missing discord-phoenix was not logged as skipped"
  [[ "$(started_apps)" == "zen-browser missioncenter code antigravity zcode ctdozlite steam ghostty-agy-swap ghostty-fish " ]] || fail "apps after the missing one did not start: '$(started_apps)'"
}

t_external_workspaces_align_to_any_connected_external_monitor() {
  export FAKE_OUTPUTS=2
  export FAKE_OUTPUTS_JSON='{"eDP-1":{"name":"eDP-1","logical":{"width":1920}},"DP-2":{"name":"DP-2","logical":{"width":2560}}}'
  run_apps_start
  grep -qxF 'niri msg action move-workspace-to-monitor --reference coding DP-2' "$CALLS" || fail "coding workspace was not moved to DP-2"
  grep -qxF 'niri msg action move-workspace-to-monitor --reference games DP-2' "$CALLS" || fail "games workspace was not moved to DP-2"
  grep -qxF 'niri msg action move-workspace-to-monitor --reference steam DP-2' "$CALLS" || fail "steam workspace was not moved to DP-2"
}

t_waydroid_is_skipped_when_its_container_is_stopped() {
  export FAKE_CONTAINER=STOPPED
  run_apps_start
  grep -qxF 'apps-start: waydroid: container not running, skipped' "$LOG" || fail "stopped Waydroid container was not logged as skipped"
  ! grep -q 'starting waydroid show-full-ui' "$LOG" || fail "Waydroid UI started while its container is stopped"
}

t_waydroid_ui_starts_when_container_and_session_run() {
  export FAKE_CONTAINER=RUNNING FAKE_SESSION=RUNNING
  run_apps_start
  grep -qxF 'apps-start: waydroid: starting waydroid show-full-ui' "$LOG" || fail "Waydroid UI did not start with the container and session running"
}

t_waydroid_container_is_requested_when_down() {
  export FAKE_CONTAINER=STOPPED
  run_apps_start
  grep -qxF 'systemctl --no-block --no-ask-password start waydroid-container.service' "$CALLS" ||
    fail "apps-start did not request a noninteractive service start"
}

t_waydroid_starts_a_session_when_service_is_ready_but_status_only_shows_stopped() {
  export FAKE_SERVICE_READY=1 FAKE_START_SESSION=1 FAKE_CONTAINER_AFTER_SESSION=RUNNING WAYDROID_SESSION_WAIT_SECONDS=2
  run_apps_start
  grep -qxF 'waydroid session start' "$CALLS" || fail "ready service did not get a session start"
  grep -qxF 'apps-start: waydroid: starting waydroid show-full-ui' "$LOG" || fail "UI was not launched after session start"
  ! grep -q 'systemctl .* start ' "$CALLS" || fail "service start was requested although the service was ready"
}

t_missing_waydroid_never_requests_a_system_service() {
  export MISSING_WAYDROID=1
  run_apps_start
  grep -qxF 'apps-start: waydroid: waydroid not found, skipped' "$LOG" || fail "missing Waydroid was not logged"
  ! grep -q 'systemctl ' "$CALLS" || fail "systemd called with no Waydroid installed"
}

t_alas_is_skipped_when_compose_file_is_missing() {
  export FAKE_CONTAINER=RUNNING FAKE_SESSION=RUNNING MISSING_COMPOSE=1
  run_apps_start
  grep -q 'apps-start: alas: .*not found, skipped' "$LOG" || fail "missing compose file was not logged"
  ! grep -q 'alas: starting' "$LOG" || fail "ALAS was launched without a compose file"
}

t_alas_docker_starts_after_waydroid_session() {
  export FAKE_CONTAINER=RUNNING FAKE_SESSION=RUNNING
  run_apps_start
  grep -q 'apps-start: waydroid: starting waydroid show-full-ui' "$LOG" || fail "Waydroid UI missing"
  grep -q 'apps-start: alas: starting docker compose' "$LOG" || fail "ALAS docker was not started"
  wline=$(grep -n 'starting waydroid show-full-ui' "$LOG" | cut -d: -f1)
  aline=$(grep -n 'alas: starting docker compose' "$LOG" | cut -d: -f1)
  [[ -n "$wline" && -n "$aline" && "$wline" -lt "$aline" ]] || fail "ALAS (line $aline) did not start after Waydroid UI (line $wline)"
}

t_alas_is_skipped_when_waydroid_is_down() {
  export FAKE_CONTAINER=STOPPED
  run_apps_start
  ! grep -q 'alas: starting' "$LOG" || fail "ALAS started although Waydroid was down"
}

t_single_monitor_moves_antigravity_to_coding() {
  export FAKE_OUTPUTS=1 FAKE_WINDOW=42
  run_apps_start
  grep -qxF 'niri msg action move-window-to-workspace coding --window-id 42' "$CALLS" ||
    fail "Antigravity window 42 was not moved to the coding workspace on a single monitor"
}

t_two_monitors_leave_antigravity_on_its_output() {
  export FAKE_OUTPUTS=2 FAKE_WINDOW=42
  run_apps_start
  ! grep -q 'move-window-to-workspace' "$CALLS" || fail "Antigravity was moved although two monitors are connected"
}

t_script_ends_by_focusing_the_browser_workspace() {
  run_apps_start
  [[ $CODE -eq 0 ]] || fail "exit code $CODE"
  [[ "$(tail -n 1 "$CALLS")" == "niri msg action focus-workspace browser" ]] ||
    fail "last niri call was '$(tail -n 1 "$CALLS")', expected focus-workspace browser"
}

t_antigravity_gets_cdp_flag_when_obsidian_prism_installed() {
  WITH_OBSIDIAN_PRISM=1 run_apps_start
  [[ $CODE -eq 0 ]] || fail "exit code $CODE"
  grep -qxF 'apps-start: antigravity: starting antigravity --remote-debugging-port=0' "$LOG" ||
    fail "antigravity did not receive --remote-debugging-port=0 when obsidian-prism is installed"
}

t_antigravity_has_no_cdp_flag_without_obsidian_prism() {
  WITH_OBSIDIAN_PRISM=0 run_apps_start
  [[ $CODE -eq 0 ]] || fail "exit code $CODE"
  grep -qxF 'apps-start: antigravity: starting antigravity' "$LOG" ||
    fail "antigravity did not start cleanly without --remote-debugging-port=0"
}

passed=0
failed=0
skipped=0
for name in $(compgen -A function | grep '^t_' | sort); do
  if ("$name"); then
    echo "PASS ${name#t_}"
    passed=$((passed + 1))
  else
    echo "FAIL ${name#t_}"
    failed=$((failed + 1))
  fi
done
echo "RESULT passed=$passed failed=$failed skipped=$skipped"
[[ $failed -eq 0 ]]
