#!/usr/bin/env bash
# Control and A/B test helper for PipeWire's Clean Voice Mic smart filter.
set -euo pipefail

FILTER_NODE_NAME="clean_voice_mic"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PVAD_PROFILE_DEFAULT="${CLEAN_VOICE_PVAD_PROFILE:-${HOME}/.local/state/clean-voice-mic/pvad-profile.bin}"

usage() {
  cat <<'EOF'
Usage: mic-filter.sh <command>

Commands:
  status                    Show Clean Voice Mic node state, smart filter flag, PVAD profile, default source, and links
  on                        Enable Clean Voice Mic smart filter live (without restarting PipeWire)
  off                       Disable (bypass) Clean Voice Mic smart filter live
  toggle                    Toggle Clean Voice Mic smart filter on/off
  test [seconds]            Record raw physical mic and Clean Voice Mic simultaneously for A/B comparison (default: 6s)
  enroll <wav> [--bg <wav>] Build/update Personal VAD speaker + background profile and reload filter service
EOF
}

die() {
  echo "error: $*" >&2
  exit 1
}

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || die "missing required command: $cmd"
}

get_filter_node_json() {
  pw-dump | jq -ce --arg name "$FILTER_NODE_NAME" '
    [.[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $name)]
    | first // empty
  '
}

get_filter_disabled() {
  local node_id="$1"
  local meta_out val
  meta_out=$(pw-metadata -n filters 2>/dev/null || true)
  val=$(printf '%s\n' "$meta_out" | awk -v id="$node_id" '
    $0 ~ ("id:" id " ") && $0 ~ /key:\x27filter\.smart\.disabled\x27/ {
      if (match($0, /value:\x27([^\x27]*)\x27/, m)) {
        last = m[1]
      }
    }
    END { print last }
  ')
  if [[ "$val" == "true" ]]; then
    echo "true"
  else
    echo "false"
  fi
}

get_default_hw_source() {
  local dump_json default_name
  dump_json=$(pw-dump)
  default_name=$(printf '%s\n' "$dump_json" | jq -r '
    [
      .[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default")
      | .metadata[]? | select(.key == "default.audio.source" or .key == "default.configured.audio.source")
      | .value.name?
    ] | map(select(. != null and . != "")) | first // empty
  ')
  if [[ -n "$default_name" && "$default_name" != "$FILTER_NODE_NAME" ]]; then
    printf '%s\n' "$default_name"
    return 0
  fi

  printf '%s\n' "$dump_json" | jq -r --arg self "$FILTER_NODE_NAME" '
    [
      .[] | select(
        .type == "PipeWire:Interface:Node"
        and .info.props["media.class"] == "Audio/Source"
        and .info.props["node.name"] != $self
        and (.info.props["filter.smart"] // false) != true
      )
      | .info.props["node.name"]
    ] | first // empty
  '
}

cmd_status() {
  require_cmd pw-dump
  require_cmd pw-metadata
  require_cmd jq

  local node_json node_id desc smart_name targetable disabled hw_source links
  if ! node_json=$(get_filter_node_json); then
    die "Clean Voice Mic node ('$FILTER_NODE_NAME') is not loaded in PipeWire"
  fi

  node_id=$(printf '%s\n' "$node_json" | jq -r '.id')
  desc=$(printf '%s\n' "$node_json" | jq -r '.info.props["node.description"] // "unknown"')
  smart_name=$(printf '%s\n' "$node_json" | jq -r '.info.props["filter.smart.name"] // "unset"')
  targetable=$(printf '%s\n' "$node_json" | jq -r '.info.props["filter.smart.targetable"] // false')
  disabled=$(get_filter_disabled "$node_id")
  hw_source=$(get_default_hw_source || true)

  echo "Node:       $desc ($FILTER_NODE_NAME, id=$node_id)"
  if [[ "$disabled" == "true" ]]; then
    echo "Filter:     DISABLED (bypassed via filter.smart.disabled=true)"
  else
    echo "Filter:     ENABLED (smart=$smart_name, targetable=$targetable)"
  fi
  echo "HW Source:  ${hw_source:-unknown}"
  if [[ -f "$PVAD_PROFILE_DEFAULT" ]]; then
    echo "Profile:    loaded ($PVAD_PROFILE_DEFAULT)"
  else
    echo "Profile:    missing ($PVAD_PROFILE_DEFAULT — passthrough fallback)"
  fi

  if command -v pw-link >/dev/null 2>&1; then
    links=$(pw-link -l 2>/dev/null | grep -B 1 -A 1 -E 'clean_voice_mic' | grep -v '^--$' || true)
    if [[ -n "$links" ]]; then
      echo "Links:"
      printf '%s\n' "$links" | sed 's/^/  /'
    else
      echo "Links:      (idle — passive filter sleeps when no app records)"
    fi
  fi
}

set_filter_disabled() {
  local value="$1"
  require_cmd pw-dump
  require_cmd pw-metadata
  require_cmd jq

  local node_json node_id
  if ! node_json=$(get_filter_node_json); then
    die "Clean Voice Mic node ('$FILTER_NODE_NAME') is not loaded in PipeWire"
  fi
  node_id=$(printf '%s\n' "$node_json" | jq -r '.id')
  pw-metadata -n filters "$node_id" filter.smart.disabled "$value" >/dev/null
  if [[ "$value" == "true" ]]; then
    echo "Clean Voice Mic: DISABLED (node id=$node_id)"
  else
    echo "Clean Voice Mic: ENABLED (node id=$node_id)"
  fi
}

cmd_toggle() {
  require_cmd pw-dump
  require_cmd pw-metadata
  require_cmd jq

  local node_json node_id disabled
  if ! node_json=$(get_filter_node_json); then
    die "Clean Voice Mic node ('$FILTER_NODE_NAME') is not loaded in PipeWire"
  fi
  node_id=$(printf '%s\n' "$node_json" | jq -r '.id')
  disabled=$(get_filter_disabled "$node_id")
  if [[ "$disabled" == "true" ]]; then
    set_filter_disabled "false"
  else
    set_filter_disabled "true"
  fi
}

analyze_wavs() {
  local raw_wav="$1"
  local clean_wav="$2"
  python3 -I -B - "$raw_wav" "$clean_wav" <<'PY'
import array
import math
import sys
import wave

def stats(path):
    with wave.open(path, "rb") as w:
        nframes = w.getnframes()
        sampwidth = w.getsampwidth()
        frames = w.readframes(nframes)
    if nframes == 0 or sampwidth != 2:
        return None
    samples = array.array("h")
    samples.frombytes(frames)
    if sys.byteorder != "little":
        samples.byteswap()
    peak = max((abs(s) for s in samples), default=0)
    mean_sq = sum(s * s for s in samples) / len(samples)
    rms = math.sqrt(mean_sq)
    peak_db = 20.0 * math.log10(peak / 32768.0) if peak > 0 else float("-inf")
    rms_db = 20.0 * math.log10(rms / 32768.0) if rms > 0 else float("-inf")
    return len(samples), rms_db, peak_db

for label, path in [("raw  ", sys.argv[1]), ("clean", sys.argv[2])]:
    res = stats(path)
    if res is None:
        print(f"  {label}: invalid or empty WAV ({path})")
        sys.exit(2)
    n, rms_db, peak_db = res
    print(f"  {label}: samples={n} rms={rms_db:.1f} dBFS peak={peak_db:.1f} dBFS ({path})")
PY
}

cmd_test() {
  local seconds="${1:-6}"
  if ! [[ "$seconds" =~ ^[0-9]+$ ]] || [[ "$seconds" -lt 1 || "$seconds" -gt 120 ]]; then
    die "duration must be an integer between 1 and 120 seconds (got: $seconds)"
  fi

  require_cmd pw-dump
  require_cmd pw-metadata
  require_cmd pw-record
  require_cmd jq
  require_cmd python3

  local node_json node_id was_disabled
  if ! node_json=$(get_filter_node_json); then
    die "Clean Voice Mic node ('$FILTER_NODE_NAME') is not loaded in PipeWire"
  fi
  node_id=$(printf '%s\n' "$node_json" | jq -r '.id')
  was_disabled=$(get_filter_disabled "$node_id")

  local hw_source
  hw_source=$(get_default_hw_source)
  [[ -n "$hw_source" ]] || die "could not find a physical hardware Audio/Source"

  # Private per-user directory: XDG_RUNTIME_DIR is 0700 and owned by us; a fixed /tmp path would let another
  # local user plant a symlink that rm -f / pw-record follow.
  local out_dir
  if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "$XDG_RUNTIME_DIR" && -O "$XDG_RUNTIME_DIR" ]]; then
    out_dir="$XDG_RUNTIME_DIR/clean-voice-mic-test"
    [[ ! -L "$out_dir" ]] || die "$out_dir is a symlink, refusing to write there"
    mkdir -p "$out_dir"
    chmod 700 "$out_dir"
  else
    out_dir=$(mktemp -d "${TMPDIR:-/tmp}/clean-voice-mic-test.XXXXXX")
  fi
  local raw_wav="$out_dir/raw.wav"
  local clean_wav="$out_dir/clean.wav"
  rm -f "$raw_wav" "$clean_wav"

  trap 'pw-metadata -n filters "'"$node_id"'" filter.smart.disabled "'"$was_disabled"'" >/dev/null 2>&1 || true' RETURN

  echo "Recording A/B sample (${seconds}s raw, then ${seconds}s filtered; hw='$hw_source')..."
  pw-metadata -n filters "$node_id" filter.smart.disabled true >/dev/null
  sleep 0.3
  echo "  [1/2] Recording RAW (${seconds}s)..."
  pw-record --rate=48000 --channels=1 --format=s16 "$raw_wav" &
  local pid_raw=$!
  sleep "$seconds"
  kill -INT "$pid_raw" 2>/dev/null || true
  wait "$pid_raw" 2>/dev/null || true

  pw-metadata -n filters "$node_id" filter.smart.disabled false >/dev/null
  sleep 0.3
  echo "  [2/2] Recording CLEAN (${seconds}s)..."
  pw-record --rate=48000 --channels=1 --format=s16 "$clean_wav" &
  local pid_clean=$!
  sleep "$seconds"
  kill -INT "$pid_clean" 2>/dev/null || true
  wait "$pid_clean" 2>/dev/null || true

  [[ -s "$raw_wav" && -s "$clean_wav" ]] || die "recording produced empty output"

  echo "Results:"
  analyze_wavs "$raw_wav" "$clean_wav"
  echo "Listen back:"
  echo "  pw-play $raw_wav"
  echo "  pw-play $clean_wav"
}

cmd_enroll() {
  local enroll_wav="${1:-}"
  [[ -n "$enroll_wav" ]] || die "usage: mic-filter.sh enroll <wav> [--bg <bg_wav>]"
  shift
  local bg_args=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --bg)
        [[ -n "${2:-}" ]] || die "--bg requires a WAV file path"
        bg_args=(--bg "$2")
        shift 2
        ;;
      *)
        die "unknown enroll option: $1"
        ;;
    esac
  done
  require_cmd python3
  local enroll_script="$SCRIPT_DIR/clean-voice-enroll.py"
  [[ -f "$enroll_script" ]] || die "missing enroll script: $enroll_script"
  python3 "$enroll_script" --enroll "$enroll_wav" "${bg_args[@]}" --out "$PVAD_PROFILE_DEFAULT"
  if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet pipewire-clean-voice-mic.service 2>/dev/null; then
    systemctl --user restart pipewire-clean-voice-mic.service
    echo "Restarted pipewire-clean-voice-mic.service with updated profile."
  else
    echo "Profile updated; restart pipewire-clean-voice-mic.service to load it."
  fi
}

main() {
  local cmd="${1:-status}"
  case "$cmd" in
    status)
      [[ $# -le 1 ]] || die "status takes no extra arguments"
      cmd_status
      ;;
    on)
      [[ $# -le 1 ]] || die "on takes no extra arguments"
      set_filter_disabled "false"
      ;;
    off)
      [[ $# -le 1 ]] || die "off takes no extra arguments"
      set_filter_disabled "true"
      ;;
    toggle)
      [[ $# -le 1 ]] || die "toggle takes no extra arguments"
      cmd_toggle
      ;;
    test)
      [[ $# -le 2 ]] || die "usage: mic-filter.sh test [seconds]"
      cmd_test "${2:-6}"
      ;;
    enroll)
      cmd_enroll "${@:2}"
      ;;
    -h|--help|help)
      usage
      ;;
    *)
      usage >&2
      die "unknown command: $cmd"
      ;;
  esac
}

main "$@"
