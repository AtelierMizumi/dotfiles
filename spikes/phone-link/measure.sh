#!/usr/bin/env bash
# Measure a running scrcpy session against OnePlus 13 over USB.
# Usage: measure.sh <label> [extra scrcpy args...]
set -euo pipefail

LABEL=${1:?label required}
shift
SERIAL=${SCRCPY_SERIAL:-d958c8cd}
STATE=${MIZU_DEV_STATE:-$HOME/.cache/mizu-dev-phone-link}
NESTED_SH=${NESTED_SH:-scripts/dev/nested-shell.sh}
LOG="$STATE/scrcpy-${LABEL}.log"
DURATION=${MEASURE_SECONDS:-6}

if [[ "$SERIAL" == "192.168.240.112:5555" ]]; then
  echo "Refusing to target Waydroid ($SERIAL)" >&2
  exit 1
fi

WAYLAND_NESTED=$(sed -n 2p "$STATE/env" 2>/dev/null || true)
NIRI_NESTED=$(sed -n 1p "$STATE/env" 2>/dev/null || true)
if [[ -z "$WAYLAND_NESTED" || -z "$NIRI_NESTED" ]]; then
  echo "Nested session env not found in $STATE/env" >&2
  exit 1
fi

rm -f "$LOG"
echo "=== [$LABEL] starting scrcpy on serial=$SERIAL ==="
env WAYLAND_DISPLAY="$WAYLAND_NESTED" NIRI_SOCKET="$NIRI_NESTED" \
  DISPLAY= \
  SDL_VIDEODRIVER=wayland \
  __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json \
  __GLX_VENDOR_LIBRARY_NAME=mesa DRI_PRIME=0 \
  scrcpy --serial "$SERIAL" --no-audio --print-fps "$@" >"$LOG" 2>&1 &
PID=$!

sleep 2.5
if ! kill -0 "$PID" 2>/dev/null; then
  echo "scrcpy exited early! log:"
  cat "$LOG"
  exit 1
fi

echo "--- niri windows ---"
NIRI_SOCKET="$NIRI_NESTED" niri msg --json windows 2>/dev/null | jq -c '.[] | {id, title, app_id, is_floating, layout: .layout.window_size}' || true

echo "--- phone displays ---"
adb -s "$SERIAL" shell "dumpsys display | grep -E 'DisplayInfo\{.*(Built-in|scrcpy|Virtual)' | sed -E 's/, supportedModes.*//'" 2>/dev/null | head -n 5 || true

echo "--- DRI fds (GPU decode) ---"
ls -l "/proc/$PID/fd" 2>/dev/null | grep '/dev/dri' || echo "no /dev/dri fd found"

echo "--- CPU/RSS sampling (${DURATION}s) ---"
CLK=$(getconf CLK_TCK)
S1=$(awk '{print $14+$15}' "/proc/$PID/stat")
T1=$(date +%s%N)
sleep "$DURATION"
if kill -0 "$PID" 2>/dev/null; then
  S2=$(awk '{print $14+$15}' "/proc/$PID/stat")
  T2=$(date +%s%N)
  RSS_KB=$(awk '/VmRSS:/ {print $2}' "/proc/$PID/status")
  CPU_PCT=$(python3 -c "ds=($S2-$S1)/$CLK; dt=($T2-$T1)/1e9; print(f'{ds/dt*100:.1f}')")
  RSS_MB=$(python3 -c "print(f'{$RSS_KB/1024:.1f}')")
  echo "CPU_ONE_CORE=${CPU_PCT}% RSS=${RSS_MB}MB"
else
  echo "scrcpy exited during measurement"
fi

if [[ "${TAKE_SHOT:-0}" == "1" ]]; then
  MIZU_DEV_STATE="$STATE" bash "$NESTED_SH" shot "spike-${LABEL}" || true
fi

echo "--- stopping scrcpy ($PID) ---"
kill -TERM "$PID" 2>/dev/null || true
for _ in $(seq 1 20); do
  kill -0 "$PID" 2>/dev/null || break
  sleep 0.1
done
wait "$PID" 2>/dev/null || true

echo "--- phone displays after stop ---"
adb -s "$SERIAL" shell "dumpsys display | grep -E 'DisplayInfo\{.*(Built-in|scrcpy|Virtual)' | sed -E 's/, supportedModes.*//'" 2>/dev/null | head -n 5 || true

echo "--- scrcpy log ---"
cat "$LOG"
