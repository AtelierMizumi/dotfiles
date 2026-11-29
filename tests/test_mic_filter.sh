#!/usr/bin/env bash
# Static config validation and fake-PATH CLI tests for Clean Voice Mic.
# shellcheck disable=SC2317,SC2329
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
CONF="$ROOT/pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf"
SCRIPT="$ROOT/scripts/mic-filter.sh"
SERVICE="$ROOT/systemd/.config/systemd/user/pipewire-clean-voice-mic.service"

fail() {
  echo "    assertion failed: $*" >&2
  exit 1
}

t_config_contains_required_safety_and_smart_props() {
  [[ -f "$CONF" ]] || fail "missing config: $CONF"
  grep -q 'flags = \[ nofail \]' "$CONF" || fail "missing nofail flag"
  grep -q 'node\.passive = true' "$CONF" || fail "missing node.passive = true"
  grep -q 'filter\.smart[[:space:]]*= true' "$CONF" || fail "missing filter.smart = true"
  grep -q 'filter\.smart\.targetable = true' "$CONF" || fail "missing filter.smart.targetable = true"
  grep -q 'node\.name[[:space:]]*= "clean_voice_mic"' "$CONF" || fail "missing clean_voice_mic node.name"
  grep -q 'node\.latency[[:space:]]*= "1024/48000"' "$CONF" || fail "missing node.latency = 1024/48000"
  grep -q 'media\.class[[:space:]]*= "Audio/Source"' "$CONF" || fail "missing Audio/Source media.class"
  ! grep -q 'filter\.smart\.target[[:space:]]*=' "$CONF" || fail "filter.smart.target must stay unset for dynamic mic switching"
}

# DeepFilterNet's LADSPA run() blocks the RT thread until its worker has filled
# a whole quantum. It starts with 1 frame (480 samples) of slack, adds a frame on
# every underrun, and panics on each underrun once the slack reaches 1 s. Only
# "Min Processing Buffer (frames)" keeps the slack from shrinking back. The floor
# must cover a full quantum plus the up-to-479-sample remainder that 1024 leaves
# over 480-sample frames, or every cycle waits on in-cycle inference again.
t_config_deepfilter_buffer_covers_quantum() {
  python3 -I -B - "$CONF" <<'PY'
import re
import sys

text = open(sys.argv[1], encoding="utf-8").read()
hop = 480
lat = re.search(r'node\.latency\s*=\s*"(\d+)/48000"', text)
assert lat, "missing node.latency"
quantum = int(lat.group(1))
m = re.search(r'"Min Processing Buffer \(frames\)"\s*=\s*(\d+)', text)
assert m, "deepfilter must set 'Min Processing Buffer (frames)'"
frames = int(m.group(1))
need = -(-(quantum + hop - 1) // hop)
assert frames >= need, (
    f"Min Processing Buffer = {frames} frames ({frames * hop} samples) cannot cover "
    f"quantum {quantum} + {hop - 1} remainder; need >= {need}"
)
assert frames <= 10, f"Min Processing Buffer = {frames} adds over 100 ms of latency"
PY
}

# The filter runs in its own pipewire process, so pipewire.service.d/10-no-swap.conf does not reach it.
t_service_keeps_the_filter_out_of_swap() {
  grep -qx 'MemorySwapMax=0' "$SERVICE" || fail "pipewire-clean-voice-mic.service must set MemorySwapMax=0"
}

t_config_dsp_nodes_and_linear_gain_bounds() {
  python3 -I -B - "$CONF" <<'PY'
import re
import sys

with open(sys.argv[1], "r", encoding="utf-8") as fh:
    text = fh.read()

required_plugins = [
    "bq_highpass",
    "/usr/lib/ladspa/libdeep_filter_ladspa.so",
    "deep_filter_mono",
    "http://lsp-plug.in/plugins/lv2/expander_mono",
    "http://lsp-plug.in/plugins/lv2/compressor_mono",
    "http://lsp-plug.in/plugins/lv2/limiter_mono",
]
for item in required_plugins:
    assert item in text, f"missing plugin/label: {item}"

# Ensure downward expander (em=0) and limiter boost disabled (boost=0)
assert re.search(r'"em"\s*=\s*0\b', text), "expander must set em = 0 (Downward)"
assert re.search(r'"cm"\s*=\s*0\b', text), "compressor must set cm = 0 (Downward)"
assert re.search(r'"boost"\s*=\s*0\b', text), "limiter must set boost = 0"

# Check linear gain thresholds are within (0, 1] rather than raw negative dB
for key in ("al", "kn", "th"):
    vals = [float(v) for v in re.findall(rf'"{key}"\s*=\s*([0-9.-]+)', text)]
    assert vals, f"no values found for {key}"
    for v in vals:
        assert 0.0 < v <= 1.0, f"port {key}={v} must be linear gain in (0, 1], not dB"

# Verify full linear chain linkage across all 7 nodes
expected_links = [
    ("hpf:Out", "deepfilter:Audio In"),
    ("deepfilter:Audio Out", "expander:in"),
    ("expander:out", "eq_mud:In"),
    ("eq_mud:Out", "eq_presence:In"),
    ("eq_presence:Out", "compressor:in"),
    ("compressor:out", "limiter:in"),
]
for src, dst in expected_links:
    pat = rf'output\s*=\s*"{re.escape(src)}"\s+input\s*=\s*"{re.escape(dst)}"'
    assert re.search(pat, text), f"missing link {src} -> {dst}"
PY
}

setup_fake_env() {
  local tmp="$1"
  local disabled="${2:-false}"
  local missing_node="${3:-0}"
  local bin="$tmp/bin"
  mkdir -p "$bin"
  FAKE_CALLS="$tmp/calls.log"
  : >"$FAKE_CALLS"

  local tool
  for tool in bash jq awk grep sed head tail cat tr sleep mkdir rm dirname; do
    ln -sf "$(command -v "$tool")" "$bin/$tool"
  done

  cat >"$bin/pw-dump" <<EOF
#!/usr/bin/env bash
if [[ "$missing_node" == "1" ]]; then
  echo '[]'
  exit 0
fi
cat <<'JSON'
[
  {
    "id": 77,
    "type": "PipeWire:Interface:Node",
    "info": {
      "props": {
        "node.name": "clean_voice_mic",
        "node.description": "Clean Voice Mic",
        "media.class": "Audio/Source",
        "filter.smart": true,
        "filter.smart.name": "clean-voice-mic",
        "filter.smart.targetable": true
      }
    }
  },
  {
    "id": 54,
    "type": "PipeWire:Interface:Node",
    "info": {
      "props": {
        "node.name": "alsa_input.pci-0000_00_1f.3.DigitalMic",
        "media.class": "Audio/Source"
      }
    }
  },
  {
    "id": 0,
    "type": "PipeWire:Interface:Metadata",
    "props": { "metadata.name": "default" },
    "metadata": [
      { "key": "default.audio.source", "value": { "name": "alsa_input.pci-0000_00_1f.3.DigitalMic" } }
    ]
  }
]
JSON
EOF

  cat >"$bin/pw-metadata" <<EOF
#!/usr/bin/env bash
echo "pw-metadata \$*" >>"$FAKE_CALLS"
if [[ "\$*" == "-n filters" ]]; then
  echo "Found \"filters\" metadata 41"
  echo "update: id:77 key:'filter.smart.disabled' value:'$disabled' type:'Spa:String:JSON'"
fi
EOF

  cat >"$bin/pw-link" <<'EOF'
#!/usr/bin/env bash
echo "alsa_input.pci-0000_00_1f.3.DigitalMic:capture_FL"
echo "  |-> capture.clean_voice_mic:input_MONO"
EOF

  chmod +x "$bin/pw-dump" "$bin/pw-metadata" "$bin/pw-link"
}

t_cli_status_enabled_and_disabled() {
  local tmp out
  tmp=$(mktemp -d)
  setup_fake_env "$tmp" "false" "0"
  out=$(PATH="$tmp/bin" bash "$SCRIPT" status) || { rm -rf "$tmp"; fail "status failed"; }
  grep -q 'Filter:     ENABLED' <<<"$out" || { rm -rf "$tmp"; fail "expected ENABLED in: $out"; }
  grep -q 'HW Source:  alsa_input.pci-0000_00_1f.3.DigitalMic' <<<"$out" || { rm -rf "$tmp"; fail "missing HW source in: $out"; }

  setup_fake_env "$tmp" "true" "0"
  out=$(PATH="$tmp/bin" bash "$SCRIPT" status) || { rm -rf "$tmp"; fail "status disabled failed"; }
  grep -q 'Filter:     DISABLED' <<<"$out" || { rm -rf "$tmp"; fail "expected DISABLED in: $out"; }
  rm -rf "$tmp"
}

t_cli_on_off_and_toggle() {
  local tmp
  tmp=$(mktemp -d)
  setup_fake_env "$tmp" "false" "0"

  PATH="$tmp/bin" bash "$SCRIPT" off >/dev/null || { rm -rf "$tmp"; fail "off failed"; }
  grep -q 'pw-metadata -n filters 77 filter\.smart\.disabled true' "$FAKE_CALLS" || { rm -rf "$tmp"; fail "off did not set disabled=true"; }

  : >"$FAKE_CALLS"
  PATH="$tmp/bin" bash "$SCRIPT" on >/dev/null || { rm -rf "$tmp"; fail "on failed"; }
  grep -q 'pw-metadata -n filters 77 filter\.smart\.disabled false' "$FAKE_CALLS" || { rm -rf "$tmp"; fail "on did not set disabled=false"; }

  : >"$FAKE_CALLS"
  PATH="$tmp/bin" bash "$SCRIPT" toggle >/dev/null || { rm -rf "$tmp"; fail "toggle failed"; }
  grep -q 'pw-metadata -n filters 77 filter\.smart\.disabled true' "$FAKE_CALLS" || { rm -rf "$tmp"; fail "toggle from false did not set true"; }

  rm -rf "$tmp"
}

t_cli_errors_cleanly_on_missing_node_and_bad_args() {
  local tmp
  tmp=$(mktemp -d)
  setup_fake_env "$tmp" "false" "1"

  if PATH="$tmp/bin" bash "$SCRIPT" status >/dev/null 2>&1; then
    rm -rf "$tmp"
    fail "expected non-zero exit when node is missing"
  fi
  if PATH="$tmp/bin" bash "$SCRIPT" test abc >/dev/null 2>&1; then
    rm -rf "$tmp"
    fail "expected non-zero exit on non-integer duration"
  fi
  if PATH="$tmp/bin" bash "$SCRIPT" bogus >/dev/null 2>&1; then
    rm -rf "$tmp"
    fail "expected non-zero exit on unknown command"
  fi

  rm -rf "$tmp"
}

t_ab_recordings_use_a_private_directory() {
  # A fixed /tmp path lets another local user plant a symlink that rm -f / pw-record would follow.
  if grep -qE '"/tmp/clean-voice-mic-test"' "$SCRIPT"; then
    fail "test recordings still go to a fixed, world-writable /tmp path"
  fi
  grep -q 'XDG_RUNTIME_DIR' "$SCRIPT" || fail "test recordings should live under XDG_RUNTIME_DIR"
  grep -q 'mktemp -d' "$SCRIPT" || fail "no private mktemp fallback when XDG_RUNTIME_DIR is unset"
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
