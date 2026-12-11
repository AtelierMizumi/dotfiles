#!/usr/bin/env bash
# The reference mic level (100%) is pinned by blocking source-volume changes from apps whose
# WebRTC AGC moves it. The denoiser's background reference is only valid at that level.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CONF="$ROOT/pipewire/.config/pipewire/pipewire-pulse.conf.d/40-pin-mic-volume.conf"

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

merged_rules() {
  local tmp
  tmp=$(mktemp -d)
  mkdir -p "$tmp/pipewire/pipewire-pulse.conf.d"
  cp "$CONF" "$tmp/pipewire/pipewire-pulse.conf.d/"
  XDG_CONFIG_HOME="$tmp" pw-config -N -r -n pipewire-pulse.conf merge pulse.rules 2>&1
  local code=$?
  rm -rf "$tmp"
  return "$code"
}

t_config_exists_and_blocks_source_volume_only() {
  [[ -f "$CONF" ]] || fail "missing config: $CONF"
  grep -q 'block-source-volume' "$CONF" || fail "missing block-source-volume quirk"
  ! grep -q 'block-sink-volume' "$CONF" || fail "must not block playback volume"
  ! grep -q 'override\.pulse\.rules' "$CONF" || fail "must append to pulse.rules, not replace the defaults"
}

t_config_covers_apps_seen_moving_the_mic() {
  # Seen in ~/.local/state/mic-volume-watch/volume.log: Discord and Zen raised/lowered the mic.
  for app in "[Dd]iscord" "zen-bin" "[Cc]hrom" "[Vv]esktop"; do
    grep -qF "$app" "$CONF" || fail "no match rule for $app"
  done
}

t_pw_config_merges_rules_and_keeps_defaults() {
  command -v pw-config >/dev/null 2>&1 || { echo "    skip: pw-config not installed"; return 0; }
  [[ -f "$CONF" ]] || fail "missing config: $CONF"
  local out
  out=$(merged_rules) || fail "pw-config could not parse the fragment: $out"
  grep -q "\"block-source-volume\"" <<<"$out" || fail "merged pulse.rules lacks block-source-volume"
  grep -q "\"force-s16-info\"" <<<"$out" || fail "merged pulse.rules lost the stock rules"
}

passed=0
failed=0
for t in $(declare -F | awk '{print $3}' | grep '^t_'); do
  if (set -e; "$t"); then
    echo "PASS $t"
    passed=$((passed + 1))
  else
    echo "FAIL $t"
    failed=$((failed + 1))
  fi
done
echo "RESULT passed=$passed failed=$failed skipped=0"
[[ $failed -eq 0 ]]
