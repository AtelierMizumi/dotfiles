#!/usr/bin/env bash
# Tests for scripts/setup-firewall.sh (reproducible UFW rules for Waydroid, KDE Connect, Minecraft SVC, libvirt).
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$ROOT/scripts/setup-firewall.sh"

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
    echo "PASS ${name#t_}"
    passed=$((passed + 1))
  else
    echo "FAIL ${name#t_}"
    echo "$output"
    failed=$((failed + 1))
  fi
}

setup_stub() {
  TMP=$(mktemp -d)
  mkdir -p "$TMP/bin"
  LOG="$TMP/ufw.log"
  : >"$LOG"
  cat >"$TMP/bin/ufw" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$LOG"
exit 0
EOF
  chmod +x "$TMP/bin/ufw"
}

t_dry_run_prints_all_expected_rules_without_running_ufw() {
  setup_stub
  trap 'rm -rf "$TMP"' EXIT
  local out
  out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT" --dry-run) || fail "dry-run exited non-zero"
  [[ ! -s "$LOG" ]] || fail "dry-run must not invoke ufw (got: $(cat "$LOG"))"
  grep -qF 'allow in on waydroid0 to any port 67 proto udp' <<<"$out" || fail "missing waydroid dhcp rule"
  grep -qF 'allow in on waydroid0 to any port 53' <<<"$out" || fail "missing waydroid dns rule"
  grep -qF 'route allow in on waydroid0' <<<"$out" || fail "missing waydroid route in"
  grep -qF 'route allow out on waydroid0' <<<"$out" || fail "missing waydroid route out"
  grep -qF 'allow 1714:1764/udp' <<<"$out" || fail "missing kdeconnect udp rule"
  grep -qF 'allow 1714:1764/tcp' <<<"$out" || fail "missing kdeconnect tcp rule"
  grep -qF 'allow 24454/udp' <<<"$out" || fail "missing simple voice chat udp rule"
  grep -qF 'allow in on virbr0 to any port 67 proto udp' <<<"$out" || fail "missing libvirt dhcp rule"
  grep -qF 'allow in on virbr0 to any port 53' <<<"$out" || fail "missing libvirt dns rule"
  grep -qF 'route allow in on virbr0' <<<"$out" || fail "missing libvirt route in"
  grep -qF 'route allow out on virbr0' <<<"$out" || fail "missing libvirt route out"
  ! grep -qF 'tailscale' <<<"$out" || fail "tailscale must be disabled by default"
}

t_with_tailscale_flag_adds_tailscale_rules() {
  setup_stub
  trap 'rm -rf "$TMP"' EXIT
  local out
  out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT" --dry-run --with-tailscale) || fail "dry-run --with-tailscale failed"
  grep -qF 'allow 41641/udp' <<<"$out" || fail "missing tailscale UDP 41641 rule"
  grep -qF 'allow in on tailscale0' <<<"$out" || fail "missing tailscale0 interface rule"
}

t_apply_requires_root_unless_test_override() {
  setup_stub
  trap 'rm -rf "$TMP"' EXIT
  if [[ $EUID -eq 0 ]]; then
    return 0
  fi
  local out code
  out=$(PATH="$TMP/bin:$PATH" bash "$SCRIPT" --apply 2>&1)
  code=$?
  [[ $code -ne 0 ]] || fail "expected non-root --apply to fail"
  grep -qi 'sudo' <<<"$out" || fail "expected sudo guidance in error output: $out"
  [[ ! -s "$LOG" ]] || fail "non-root --apply must not invoke ufw"
}

t_apply_with_stub_invokes_expected_ufw_commands_and_reload() {
  setup_stub
  trap 'rm -rf "$TMP"' EXIT
  PATH="$TMP/bin:$PATH" UFW_TEST_ALLOW_NONROOT=1 bash "$SCRIPT" --apply >/dev/null || fail "--apply failed with stub"
  grep -qFx 'default deny incoming' "$LOG" || fail "missing default deny incoming"
  grep -qFx 'default allow outgoing' "$LOG" || fail "missing default allow outgoing"
  grep -qFx 'default deny routed' "$LOG" || fail "missing default deny routed"
  grep -qF 'allow 1714:1764/udp comment kdeconnect' "$LOG" || fail "missing kdeconnect udp apply"
  grep -qF 'allow 1714:1764/tcp comment kdeconnect' "$LOG" || fail "missing kdeconnect tcp apply"
  grep -qF 'allow 24454/udp comment minecraft-simple-voice-chat' "$LOG" || fail "missing voice chat apply"
  grep -qF 'route allow out on virbr0 comment libvirt forward out' "$LOG" || fail "missing virbr0 forward out apply"
  grep -qFx -- '--force enable' "$LOG" || fail "missing ufw --force enable"
  grep -qFx 'reload' "$LOG" || fail "missing ufw reload"
  ! grep -qF 'tailscale' "$LOG" || fail "tailscale must not be applied by default"
}

t_unknown_flag_exits_nonzero() {
  local code
  bash "$SCRIPT" --bogus >/dev/null 2>&1
  code=$?
  [[ $code -ne 0 ]] || fail "unknown flag should exit non-zero"
}

for name in $(compgen -A function | grep '^t_' | sort); do
  run_test "$name"
done
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
