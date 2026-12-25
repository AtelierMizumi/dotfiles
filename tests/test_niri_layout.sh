#!/usr/bin/env bash
# Tests for niri/.config/niri/scripts/niri-layout-save and niri-layout-restore. Save must record a workspace
# index separately from its name, because niri only accepts an index or a real name as a workspace reference.
# Restore must move a window on an unnamed workspace by that numeric index, after it has moved the window to the
# saved monitor, and must keep moving named workspaces by name. A fake niri on a private PATH answers the queries
# from fixtures and records every action in $CALLS.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SAVE="$ROOT/niri/.config/niri/scripts/niri-layout-save"
RESTORE="$ROOT/niri/.config/niri/scripts/niri-layout-restore"

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

# make_env <windows-json> <workspaces-json>: private PATH with a fake niri and fixtures; sets TMP, CALLS, STATE.
make_env() {
  TMP=$(mktemp -d)
  local bin="$TMP/bin" tool
  mkdir -p "$bin" "$TMP/state/niri"
  STATE="$TMP/state"
  CALLS="$TMP/calls.log"
  : >"$CALLS"
  printf '%s' "$1" >"$TMP/windows.json"
  printf '%s' "$2" >"$TMP/workspaces.json"
  for tool in bash jq sleep cat mktemp rm mkdir mv dirname rmdir; do
    ln -s "$(command -v "$tool")" "$bin/$tool"
  done
  cat >"$bin/niri" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$CALLS"
case "\$*" in
  "msg --json windows") cat "$TMP/windows.json" ;;
  "msg --json workspaces") cat "$TMP/workspaces.json" ;;
  "msg --json outputs")
    if [[ -f "$TMP/outputs.json" ]]; then
      cat "$TMP/outputs.json"
    else
      echo '{"eDP-1":{"name":"eDP-1"},"HDMI-A-1":{"name":"HDMI-A-1"}}'
    fi
    ;;
  *) exit 0 ;;
esac
EOF
  chmod +x "$bin/niri"
}

# run_script <script>: runs a script with only the fake binaries on its PATH, so the test itself keeps its tools.
run_script() {
  env PATH="$TMP/bin" XDG_STATE_HOME="$STATE" NIRI_LAYOUT_RULES_OUT="$TMP/layout-rules.kdl" LAYOUT_RESTORE_TIMEOUT=2 "$@"
}

cleanup_env() {
  rm -rf "$TMP"
}

WINDOW_ZEN='[{"id":5,"app_id":"zen","title":"Alas","workspace_id":7,"is_floating":false,"layout":{"window_size":[942,1010],"tile_size":[942,1010],"tile_pos_in_workspace_view":[0,0]}}]'
UNNAMED_WS_EDP='[{"id":7,"idx":2,"name":null,"output":"eDP-1"}]'
NAMED_WS_HDMI='[{"id":7,"idx":1,"name":"coding","output":"HDMI-A-1"}]'

t_save_records_index_for_unnamed_workspace() {
  make_env "$WINDOW_ZEN" "$UNNAMED_WS_EDP"
  run_script "$SAVE" >/dev/null 2>&1 || { cleanup_env; fail "save exited with an error"; }
  local layout="$STATE/niri/layout.json"
  [[ "$(jq -r '.windows[0].workspace_index' "$layout")" == "2" ]] ||
    { cleanup_env; fail "workspace_index was $(jq -c '.windows[0].workspace_index' "$layout"), expected 2"; }
  [[ "$(jq -c '.windows[0].workspace' "$layout")" == "null" ]] ||
    { cleanup_env; fail "workspace name for an unnamed workspace should be null"; }
  cleanup_env
}

t_save_records_name_and_index_for_named_workspace() {
  make_env "$WINDOW_ZEN" "$NAMED_WS_HDMI"
  run_script "$SAVE" >/dev/null 2>&1 || { cleanup_env; fail "save exited with an error"; }
  local layout="$STATE/niri/layout.json"
  [[ "$(jq -r '.windows[0].workspace' "$layout")" == "coding" ]] ||
    { cleanup_env; fail "workspace name was not kept"; }
  [[ "$(jq -r '.windows[0].workspace_index' "$layout")" == "1" ]] ||
    { cleanup_env; fail "workspace_index was not recorded"; }
  cleanup_env
}

t_restore_moves_unnamed_workspace_by_index_after_monitor() {
  make_env "$WINDOW_ZEN" "$UNNAMED_WS_EDP"
  mkdir -p "$STATE/niri"
  cat >"$STATE/niri/layout.json" <<'JSON'
{"version":1,"windows":[{"app_id":"zen","title":"Alas","workspace":null,"workspace_index":2,"output":"eDP-1","is_floating":false,"width":null,"height":null,"x":null,"y":null}]}
JSON
  run_script "$RESTORE" >/dev/null 2>&1
  if grep -q 'idx2' "$CALLS"; then
    cleanup_env
    fail "restore passed the invalid reference 'idx2' to niri: $(grep idx2 "$CALLS")"
  fi
  local mon ws
  mon=$(grep -n 'move-window-to-monitor eDP-1 --id 5' "$CALLS" | head -n 1 | cut -d: -f1)
  ws=$(grep -n 'move-window-to-workspace 2 --window-id 5' "$CALLS" | head -n 1 | cut -d: -f1)
  [[ -n "$ws" ]] || { cat "$CALLS" >&2; cleanup_env; fail "window was not moved to workspace index 2"; }
  [[ -n "$mon" ]] || { cleanup_env; fail "window was not moved to monitor eDP-1"; }
  (( mon < ws )) || { cleanup_env; fail "monitor move must come before the index move"; }
  cleanup_env
}

t_restore_moves_named_workspace_by_name() {
  make_env "$WINDOW_ZEN" "$NAMED_WS_HDMI"
  mkdir -p "$STATE/niri"
  cat >"$STATE/niri/layout.json" <<'JSON'
{"version":1,"windows":[{"app_id":"zen","title":"Alas","workspace":"coding","workspace_index":1,"output":"HDMI-A-1","is_floating":false,"width":null,"height":null,"x":null,"y":null}]}
JSON
  run_script "$RESTORE" >/dev/null 2>&1
  grep -q 'move-window-to-workspace coding --window-id 5' "$CALLS" ||
    { cat "$CALLS" >&2; cleanup_env; fail "named workspace was not moved by name"; }
  cleanup_env
}

t_restore_title_with_tab_does_not_shift_fields() {
  make_env '[{"id":5,"app_id":"zen","title":"Part one\\tPart two","workspace_id":7,"is_floating":false,"layout":{}}]' "$NAMED_WS_HDMI"
  mkdir -p "$STATE/niri"
  printf '%s\n' '{"version":1,"windows":[{"app_id":"zen","title":"Part one\tPart two","workspace":"coding","workspace_index":1,"output":"HDMI-A-1","is_floating":false}]}' >"$STATE/niri/layout.json"
  run_script "$RESTORE" >/dev/null 2>&1
  grep -q 'move-window-to-workspace coding --window-id 5' "$CALLS" ||
    { cat "$CALLS" >&2; cleanup_env; fail "tab in title corrupted restore fields"; }
  cleanup_env
}

t_restore_does_not_block_available_windows_behind_missing_ones() {
  make_env "$WINDOW_ZEN" "$NAMED_WS_HDMI"
  trap cleanup_env EXIT
  printf '%s\n' '{"version":1,"windows":[{"app_id":"absent"},{"app_id":"zen","workspace":"coding"}]}' >"$STATE/niri/layout.json"
  run_script "$RESTORE" || fail 'restore failed'
  grep -q 'move-window-to-workspace coding --window-id 5' "$CALLS" || fail 'available window was not restored'
}

t_restore_uses_signed_deltas_for_floating_position() {
  make_env '[{"id":5,"app_id":"zen","is_floating":true,"layout":{"tile_pos_in_workspace_view":[30,50]}}]' '[]'
  trap cleanup_env EXIT
  printf '%s\n' '{"version":1,"windows":[{"app_id":"zen","is_floating":true,"x":100,"y":30}]}' >"$STATE/niri/layout.json"
  run_script "$RESTORE" || fail 'restore failed'
  grep -qxF 'msg action move-floating-window --id 5 --x=+70 --y=-20' "$CALLS" || fail 'floating position was not moved by a signed delta'
}

t_save_keeps_existing_snapshot_when_window_data_is_invalid() {
  make_env 'invalid JSON' "$NAMED_WS_HDMI"
  trap cleanup_env EXIT
  printf 'old snapshot\n' >"$STATE/niri/layout.json"
  if run_script "$SAVE" >/dev/null 2>&1; then fail 'save accepted invalid window data'; fi
  grep -qxF 'old snapshot' "$STATE/niri/layout.json" || fail 'invalid data destroyed the existing snapshot'
}

t_generated_rules_escape_app_and_workspace_and_round_sizes() {
  make_env '[{"id":5,"app_id":"app.+[x]\"","workspace_id":7,"is_floating":false,"layout":{"window_size":[942.5,1009.75]}}]' '[{"id":7,"idx":1,"name":"Desk \"Work\"","output":"eDP-1"}]'
  trap cleanup_env EXIT
  run_script "$SAVE" >/dev/null 2>&1 || fail 'save failed'
  local rules="$TMP/layout-rules.kdl"
  grep -qF 'match app-id="^app\\.\\+\\[x\\]\"$"' "$rules" || fail 'app ID was not escaped as a literal regex and KDL string'
  grep -qF 'open-on-workspace "Desk \"Work\""' "$rules" || fail 'workspace was not escaped as a KDL string'
  grep -qF 'fixed 943;' "$rules" || fail 'logical width was not rounded'
  grep -qF 'fixed 1010;' "$rules" || fail 'logical height was not rounded'
  if command -v niri >/dev/null 2>&1; then
    niri validate -c "$rules" || fail 'niri rejected generated rules'
  fi
}

t_save_records_output_role_for_internal_and_external() {
  make_env "$WINDOW_ZEN" "$NAMED_WS_HDMI"
  trap cleanup_env EXIT
  run_script "$SAVE" >/dev/null 2>&1 || fail 'save failed'
  [[ "$(jq -r '.windows[0].output_role' "$STATE/niri/layout.json")" == "external" ]] ||
    fail "expected output_role=external, got $(jq -r '.windows[0].output_role' "$STATE/niri/layout.json")"
}

t_restore_maps_external_output_dynamically_for_office_monitor() {
  make_env "$WINDOW_ZEN" '[{"id":7,"idx":1,"name":"coding","output":"DP-2"}]'
  trap cleanup_env EXIT
  echo '{"eDP-1":{"name":"eDP-1"},"DP-2":{"name":"DP-2"}}' >"$TMP/outputs.json"
  cat >"$STATE/niri/layout.json" <<'JSON'
{"version":1,"windows":[{"app_id":"zen","title":"Alas","workspace":"coding","workspace_index":1,"output":"HDMI-A-1","output_role":"external","is_floating":false}]}
JSON
  run_script "$RESTORE" >/dev/null 2>&1 || fail 'restore failed'
  grep -q 'move-workspace-to-monitor --reference coding DP-2' "$CALLS" ||
    { cat "$CALLS" >&2; fail "named external workspace was not moved to connected DP-2"; }
  grep -q 'move-window-to-monitor DP-2 --id 5' "$CALLS" ||
    { cat "$CALLS" >&2; fail "external window was not moved to connected DP-2"; }
}

t_restore_falls_back_to_internal_when_external_unplugged() {
  make_env "$WINDOW_ZEN" '[{"id":7,"idx":1,"name":"coding","output":"eDP-1"}]'
  trap cleanup_env EXIT
  echo '{"eDP-1":{"name":"eDP-1"}}' >"$TMP/outputs.json"
  cat >"$STATE/niri/layout.json" <<'JSON'
{"version":1,"windows":[{"app_id":"zen","title":"Alas","workspace":"coding","workspace_index":1,"output":"HDMI-A-1","output_role":"external","is_floating":false}]}
JSON
  run_script "$RESTORE" >/dev/null 2>&1 || fail 'restore failed'
  grep -q 'move-window-to-monitor eDP-1 --id 5' "$CALLS" ||
    { cat "$CALLS" >&2; fail "external window did not fall back to eDP-1 when unplugged"; }
}

t_restore_and_rules_support_title_match_when_app_id_is_null() {
  make_env '[{"id":16,"app_id":null,"title":"ctdozlite","workspace_id":1,"is_floating":false,"layout":{"window_size":[942,1010]}}]' '[{"id":1,"idx":1,"name":"browser","output":"eDP-1"}]'
  trap cleanup_env EXIT
  run_script "$SAVE" >/dev/null 2>&1 || fail 'save failed'
  local rules="$TMP/layout-rules.kdl"
  grep -qF 'match title="^ctdozlite$"' "$rules" ||
    { cat "$rules" >&2; fail 'null app_id window did not get a title match rule'; }
  grep -qF 'open-on-workspace "browser"' "$rules" || fail 'ctdozlite rule missing workspace browser'
  : >"$CALLS"
  run_script "$RESTORE" >/dev/null 2>&1 || fail 'restore failed'
  grep -q 'move-window-to-workspace browser --window-id 16' "$CALLS" ||
    { cat "$CALLS" >&2; fail 'null app_id window (ctdozlite) was not restored by title'; }
}

t_restore_prioritizes_exact_title_matches_across_same_app_id() {
  make_env '[{"id":7,"app_id":"zen","title":"Alas — Zen Browser","workspace_id":2,"is_floating":false,"layout":{}},{"id":6,"app_id":"zen","title":"New Tab — Zen Browser","workspace_id":2,"is_floating":false,"layout":{}}]' '[{"id":2,"idx":1,"name":"coding","output":"HDMI-A-1"},{"id":4,"idx":2,"name":"monitor","output":"eDP-1"}]'
  trap cleanup_env EXIT
  cat >"$STATE/niri/layout.json" <<'JSON'
{"version":1,"windows":[
  {"app_id":"zen","title":"Facebook — Zen Browser","workspace":"coding","output":"HDMI-A-1","output_role":"external","is_floating":false},
  {"app_id":"zen","title":"Alas — Zen Browser","workspace":"monitor","output":"eDP-1","output_role":"internal","is_floating":false}
]}
JSON
  run_script "$RESTORE" >/dev/null 2>&1 || fail 'restore failed'
  grep -q 'move-window-to-workspace monitor --window-id 7' "$CALLS" ||
    { cat "$CALLS" >&2; fail 'Alas Zen window (id 7) was not matched to monitor workspace'; }
  grep -q 'move-window-to-workspace coding --window-id 6' "$CALLS" ||
    { cat "$CALLS" >&2; fail 'other Zen window (id 6) was not matched to coding workspace'; }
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
