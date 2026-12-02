#!/usr/bin/env bash
# Static validation tests for PipeWire audio quality/latency tuning and sof-hda-dsp jack autoswitch.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PW_DIR="$ROOT/pipewire/.config/pipewire"
WP_DIR="$ROOT/pipewire/.config/wireplumber/wireplumber.conf.d"
WP_SCRIPTS="$ROOT/pipewire/.local/share/wireplumber/scripts"

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

t_device_profiles_unlocks_sof_hda_dsp() {
  local conf="$WP_DIR/51-device-profiles.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  ! grep -q 'skl_hda_dsp_generic' "$conf" || fail "51-device-profiles.conf must not lock skl_hda_dsp_generic"
  ! grep -qE 'HiFi.*Speaker' "$conf" || fail "51-device-profiles.conf must not hardcode Speaker profile"
  grep -q 'alsa_card\.pci-0000_01_00\.1' "$conf" || fail "missing NVidia HDMI profile rule"
  grep -q 'output:hdmi-stereo' "$conf" || fail "missing output:hdmi-stereo action"
}

t_sof_headphone_autoswitch_conf_registers_lua_hook() {
  local conf="$WP_DIR/54-sof-headphone-autoswitch.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -q 'sof-headphone-autoswitch\.lua' "$conf" || fail "missing script reference"
  grep -q 'type = script/lua' "$conf" || fail "missing script/lua type"
  grep -q 'hooks\.custom\.sof-headphone-autoswitch = required' "$conf" || fail "hook not required in main profile"
}

t_sof_headphone_autoswitch_lua_logic() {
  local lua="$WP_SCRIPTS/sof-headphone-autoswitch.lua"
  [[ -f "$lua" ]] || fail "missing script: $lua"
  grep -q 'alsa_card\.pci-0000_00_1f\.3-platform-skl_hda_dsp_generic' "$lua" || fail "missing target device name"
  grep -q '"EnumRoute"' "$lua" || fail "must inspect EnumRoute"
  grep -q '\[Out\] Headphones' "$lua" || fail "must watch [Out] Headphones route"
  grep -q 'save = false' "$lua" || fail "profile switch must use save = false"
  grep -q '"off"' "$lua" || fail "must guard against overriding off profile"
  grep -q '"pro-audio"' "$lua" || fail "must guard against overriding pro-audio profile"
}

t_pipewire_clock_quality_and_latency() {
  local conf="$PW_DIR/pipewire.conf.d/10-osu-lowlatency.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -qE 'default\.clock\.quantum[[:space:]]*=[[:space:]]*512' "$conf" || fail "missing default.clock.quantum = 512"
  grep -qE 'default\.clock\.min-quantum[[:space:]]*=[[:space:]]*64' "$conf" || fail "missing default.clock.min-quantum = 64"
  for rate in 44100 48000 96000 192000; do
    grep -q "$rate" "$conf" || fail "missing allowed sample rate $rate"
  done
}

t_pipewire_client_audio_quality() {
  local conf="$PW_DIR/client.conf.d/10-audio-quality.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -qE 'resample\.quality[[:space:]]*=[[:space:]]*10' "$conf" || fail "missing resample.quality = 10"
  grep -qE 'dither\.method[[:space:]]*=[[:space:]]*wannamaker3' "$conf" || fail "missing dither.method = wannamaker3"
}

t_pipewire_pulse_latency_and_quality() {
  local conf="$PW_DIR/pipewire-pulse.conf.d/10-osu-lowlatency.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -qE 'pulse\.min\.req[[:space:]]*=[[:space:]]*128/48000' "$conf" || fail "missing pulse.min.req = 128/48000"
  grep -qE 'pulse\.default\.req[[:space:]]*=[[:space:]]*512/48000' "$conf" || fail "missing pulse.default.req = 512/48000"
  grep -qE 'resample\.quality[[:space:]]*=[[:space:]]*10' "$conf" || fail "missing resample.quality = 10"
  grep -qE 'dither\.method[[:space:]]*=[[:space:]]*wannamaker3' "$conf" || fail "missing dither.method = wannamaker3"
}

t_wireplumber_priorities_and_no_forced_pci_period() {
  local conf="$WP_DIR/52-osu-lowlatency.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -q 'priority\.session = 3000' "$conf" || fail "missing USB DAC priority 3000"
  grep -q 'priority\.session = 2500' "$conf" || fail "missing PCI analog priority 2500"
  grep -q 'priority\.session = 100' "$conf" || fail "missing HDMI priority 100"
  grep -q 'Headphones' "$conf" || fail "missing Headphones suspend rule"
  grep -q 'Speaker' "$conf" || fail "missing Speaker suspend rule"
  ! grep -qE '^[[:space:]]*api\.alsa\.period-size' "$conf" || fail "must not force api.alsa.period-size on PCI HDA"
}

t_wireplumber_dont_restore_off_profile() {
  local conf="$WP_DIR/50-dont-restore-off-profile.conf"
  [[ -f "$conf" ]] || fail "missing config: $conf"
  grep -q 'session\.dont-restore-off-profile = true' "$conf" || fail "missing session.dont-restore-off-profile = true"
}

t_no_disabled_or_backup_files_in_pipewire_pkg() {
  local bad
  bad=$(find "$ROOT/pipewire" -name '*.bak*' -o -name '*.disabled*' 2>/dev/null || true)
  [[ -z "$bad" ]] || fail "unexpected backup/disabled files in pipewire/: $bad"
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
