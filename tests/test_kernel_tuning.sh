#!/usr/bin/env bash
# Verify CachyOS kernel tuning configs, apply script dry-run, and documentation.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT" || exit 2

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

t_tuned_profile_overrides_swappiness_for_zram() {
  local f="system/etc/tuned/profiles/cachyos-performance/tuned.conf"
  [[ -f "$f" ]] || fail "missing $f"
  grep -q '^include=throughput-performance$' "$f" || fail "$f does not include throughput-performance"
  grep -q '^vm\.swappiness=100$' "$f" || fail "$f does not set vm.swappiness=100"
}

t_tuned_ppd_maps_performance_profile() {
  local f="system/etc/tuned/ppd.conf"
  [[ -f "$f" ]] || fail "missing $f"
  grep -q '^performance=cachyos-performance$' "$f" || fail "$f does not map performance to cachyos-performance"
}

t_scx_loader_config_uses_scx_lavd() {
  local f="system/etc/scx_loader.toml"
  [[ -f "$f" ]] || fail "missing $f"
  grep -q '^default_sched = "scx_lavd"$' "$f" || fail "$f does not set scx_lavd"
}

t_sysctl_osu_latency_preserved() {
  local f="system/etc/sysctl.d/99-osu-latency.conf"
  [[ -f "$f" ]] || fail "missing $f"
  grep -q '^vm\.dirty_background_bytes = 134217728' "$f" || fail "$f missing dirty_background_bytes"
  grep -q '^kernel\.split_lock_mitigate = 0' "$f" || fail "$f missing split_lock_mitigate=0"
}

t_apply_script_valid_bash_and_dry_run() {
  local s="scripts/apply-kernel-tuning.sh"
  [[ -f "$s" ]] || fail "missing $s"
  bash -n "$s" || fail "syntax error in $s"
  local out
  out=$(bash "$s" --dry-run 2>&1) || fail "--dry-run exited non-zero: $out"
  grep -q 'cachyos-performance' <<<"$out" || fail "--dry-run output missing cachyos-performance"
  grep -q 'ananicy-cpp.service' <<<"$out" || fail "--dry-run output missing ananicy-cpp disable step"
}

t_kernel_tuning_doc_exists() {
  local d="docs/KERNEL-TUNING.md"
  [[ -f "$d" ]] || fail "missing $d"
  grep -q 'linux-cachyos' "$d" || fail "$d missing linux-cachyos"
  grep -q 'cachyos-performance' "$d" || fail "$d missing cachyos-performance"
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
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
