#!/usr/bin/env bash
# Pin the ES9280 USB DAC (JCally JM80E) hardware PCM mixer to 100% after every plug/replug.
# The DAC's USB audio driver/firmware resets PCM to its default (~69%) a few seconds after the
# card appears, so a single write is not enough: hold 100% for HOLD_SECONDS, correcting any drift.
# PipeWire runs in soft-mixer mode for this device (wireplumber 56-usb-dac-unity-volume.conf),
# so nothing else sets the hardware volume.
# Called by udev as root with the ALSA card number:  dac-pin-volume <card-number>
set -u

card="${1:?usage: dac-pin-volume <card-number>}"
HOLD_SECONDS=30

current_percent() {
  amixer -c "$card" sget PCM 2>/dev/null | grep -o '\[[0-9]*%\]' | head -1
}

# The PCM control can appear a moment after the card; wait for it (up to ~10 s).
ready=0
for _ in $(seq 1 20); do
  if amixer -q -c "$card" sset PCM 100% 2>/dev/null; then ready=1; break; fi
  sleep 0.5
done
if [ "$ready" -eq 0 ]; then
  logger -t dac-pin-volume "card $card: PCM control not found, volume not pinned"
  exit 1
fi

fixes=0
end=$((SECONDS + HOLD_SECONDS))
while [ "$SECONDS" -lt "$end" ]; do
  if [ "$(current_percent)" != "[100%]" ]; then
    amixer -q -c "$card" sset PCM 100% 2>/dev/null && fixes=$((fixes + 1))
  fi
  sleep 1
done

logger -t dac-pin-volume "card $card: PCM held at 100% for ${HOLD_SECONDS}s (corrected drift ${fixes}x), now $(current_percent)"
exit 0
