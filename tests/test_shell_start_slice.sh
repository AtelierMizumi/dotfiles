#!/usr/bin/env bash
# Tests for niri/.config/niri/scripts/shell-start (session.slice move): when it runs inside niri's app scope (app.slice/app-niri-shell\x2dstart-N.scope)
# it moves itself into session.slice through systemd's StartTransientUnit before it starts the shell, so the shell and the
# apps it starts no longer share a cgroup. Anywhere else it leaves the cgroup alone, and a failed move never stops the shell.
# MIZU_CGROUP_FILE stands in for /proc/self/cgroup. PATH holds only fakes and the few tools the script needs, so a real
# busctl, qs or env on this machine cannot leak into a test. Calls are checked in $CALLS (fake busctl writes them).
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/niri/.config/niri/scripts/shell-start"
BASH_BIN=$(command -v bash)

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

APP_SCOPE_CGROUP='0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-niri-shell\x2dstart-1234.scope'
ONEPLUS_APP_SCOPE_CGROUP='0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-niri-oneplus\x2dstart-5678.scope'
SESSION_CGROUP='0::/user.slice/user-1000.slice/user@1000.service/session.slice/mizu-shell-9.scope'
DISCORD_CGROUP='0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-niri-discord-99.scope'

# Runs shell-start once with the given cgroup line. Environment inputs, all optional:
#   MISSING_BUSCTL=1      no busctl on PATH
#   FAKE_BUSCTL_CODE      exit status of the fake busctl (default 0)
#   NO_CGROUP_FILE=1      MIZU_CGROUP_FILE points at a file that does not exist
# Outputs: CALLS (busctl calls), QS_PPID (the shell's pid, as qs saw it), QS_MOVED (yes when busctl ran before qs),
# ERR (stderr), CODE (exit status).
run_shell_start() {
  local cgroup_line=$1
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  local bin="$TMP/bin" state="$TMP/state" conf="$TMP/config" tool
  mkdir -p "$bin" "$state" "$conf/niri"
  printf 'mizu\n' >"$conf/niri/shell"
  CALLS="$TMP/calls.log"
  : >"$CALLS"
  ERR="$TMP/err.log"

  for tool in bash tr env sleep cat; do
    ln -s "$(command -v "$tool")" "$bin/$tool"
  done

  # qs: records its parent (shell-start's own pid), whether busctl had already run, and the cgroup it was started in
  # (the cgroup file as the shell sees it), then exits cleanly.
  cat >"$bin/qs" <<'FAKEQS'
#!/usr/bin/env bash
echo "$PPID" >"$FAKE_STATE/qs.ppid"
if [[ -s "$FAKE_CALLS" ]]; then echo moved >"$FAKE_STATE/qs.moved"; fi
cat "$MIZU_CGROUP_FILE" >"$FAKE_STATE/qs.cgroup" 2>/dev/null || true
exit 0
FAKEQS
  # busctl: records the call. A successful call moves the fake cgroup, FAKE_MOVE_DELAY seconds later, the way systemd
  # moves the pid after StartTransientUnit has already returned. FAKE_NO_MOVE=1 succeeds without moving anything.
  cat >"$bin/busctl" <<'FAKEBUSCTL'
#!/usr/bin/env bash
echo "$*" >>"$FAKE_CALLS"
if [[ "${FAKE_BUSCTL_CODE:-0}" -eq 0 && -z "${FAKE_NO_MOVE:-}" ]]; then
  ( sleep "${FAKE_MOVE_DELAY:-0}"; printf '%s\n' "$FAKE_MOVED_CGROUP" >"$MIZU_CGROUP_FILE" ) &
fi
exit "${FAKE_BUSCTL_CODE:-0}"
FAKEBUSCTL
  chmod +x "$bin/qs"
  [[ -n "${MISSING_BUSCTL:-}" ]] || chmod +x "$bin/busctl"

  local cgroup_file="$TMP/cgroup"
  if [[ -z "${NO_CGROUP_FILE:-}" ]]; then
    printf '%s\n' "$cgroup_line" >"$cgroup_file"
  else
    cgroup_file="$TMP/missing"
  fi

  env -i PATH="$bin" HOME="$TMP" XDG_CONFIG_HOME="$conf" MIZU_CGROUP_FILE="$cgroup_file" MIZU_RESTART_DELAY=0 \
    FAKE_CALLS="$CALLS" FAKE_STATE="$state" FAKE_BUSCTL_CODE="${FAKE_BUSCTL_CODE:-0}" \
    FAKE_MOVE_DELAY="${FAKE_MOVE_DELAY:-0}" FAKE_NO_MOVE="${FAKE_NO_MOVE:-}" FAKE_MOVED_CGROUP="$SESSION_CGROUP" \
    "$BASH_BIN" "$SCRIPT" >/dev/null 2>"$ERR"
  CODE=$?
  [[ -f "$state/qs.ppid" ]] || fail "shell-start never started the shell (exit $CODE): $(cat "$ERR")"
  QS_PPID=$(cat "$state/qs.ppid")
  if [[ -f "$state/qs.moved" ]]; then QS_MOVED=yes; else QS_MOVED=no; fi
  QS_CGROUP=$(cat "$state/qs.cgroup" 2>/dev/null || true)
}

# The exact busctl call from the spec, for the pid that owns the shell.
expected_call() {
  echo "--user call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager StartTransientUnit ssa(sv)a(sa(sv)) mizu-shell-$1.scope fail 2 PIDs au 1 $1 Slice s session.slice 0"
}

t_moves_out_of_app_scope() {
  run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE, expected 0"
  [[ "$(wc -l <"$CALLS")" -eq 1 ]] || fail "expected one busctl call, got: $(cat "$CALLS")"
  [[ "$(cat "$CALLS")" == "$(expected_call "$QS_PPID")" ]] || fail "busctl call was: $(cat "$CALLS")"
  [[ "$QS_MOVED" == yes ]] || fail "the move must happen before the shell starts"
  [[ "$QS_CGROUP" == "$SESSION_CGROUP" ]] || fail "the shell started in: $QS_CGROUP"
}

t_moves_out_of_oneplus_app_scope() {
  run_shell_start "$ONEPLUS_APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE, expected 0"
  [[ "$(wc -l <"$CALLS")" -eq 1 ]] || fail "expected one busctl call, got: $(cat "$CALLS")"
  [[ "$(cat "$CALLS")" == "$(expected_call "$QS_PPID")" ]] || fail "busctl call was: $(cat "$CALLS")"
  [[ "$QS_MOVED" == yes ]] || fail "the move must happen before the shell starts"
  [[ "$QS_CGROUP" == "$SESSION_CGROUP" ]] || fail "the shell started in: $QS_CGROUP"
}

t_shell_starts_only_after_the_move_lands() {
  # systemd finishes the move after busctl has returned; the shell must wait for it, or it forks from the app scope.
  FAKE_MOVE_DELAY=0.3 run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE, expected 0"
  [[ "$QS_CGROUP" == "$SESSION_CGROUP" ]] || fail "the shell started in: $QS_CGROUP"
}

t_move_that_never_lands_is_not_fatal() {
  FAKE_NO_MOVE=1 run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE when the move never lands, expected 0"
  grep -q 'could not move' "$ERR" || fail "no warning on stderr: $(cat "$ERR")"
}

t_leaves_session_cgroup_alone() {
  run_shell_start "$SESSION_CGROUP"
  [[ ! -s "$CALLS" ]] || fail "busctl must not run from session.slice: $(cat "$CALLS")"
}

t_leaves_other_app_alone() {
  run_shell_start "$DISCORD_CGROUP"
  [[ ! -s "$CALLS" ]] || fail "busctl must not run from another app's scope: $(cat "$CALLS")"
}

t_failed_move_is_not_fatal() {
  FAKE_BUSCTL_CODE=1 run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE after a failed move, expected 0"
  grep -q 'could not move' "$ERR" || fail "no warning on stderr: $(cat "$ERR")"
}

t_missing_busctl_is_not_fatal() {
  MISSING_BUSCTL=1 run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE without busctl, expected 0"
}

t_missing_cgroup_file_is_not_fatal() {
  NO_CGROUP_FILE=1 run_shell_start "$APP_SCOPE_CGROUP"
  [[ "$CODE" -eq 0 ]] || fail "exit $CODE without a cgroup file, expected 0"
  [[ ! -s "$CALLS" ]] || fail "busctl must not run without a cgroup file"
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
