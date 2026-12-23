#!/usr/bin/env python3
"""Stream 3 smoothed audio energy bands (bass, mid, treble in 0..1) from PipeWire.

Designed to be spawned on demand by MediaAura.qml ONLY while the player popup is
open and playing; terminates pw-record cleanly on SIGTERM/SIGINT/BrokenPipe.
"""

from __future__ import annotations

import signal
import subprocess
import sys

import numpy as np

SAMPLE_RATE = 48000
CHUNK_SAMPLES = 1600  # ~30 fps
CHUNK_BYTES = CHUNK_SAMPLES * 4  # float32 mono

BANDS = (
    (20.0, 180.0),     # bass
    (180.0, 2000.0),   # mid
    (2000.0, 10000.0), # treble
)

_WINDOW_CACHE: dict[int, np.ndarray] = {}


def _hann(n: int) -> np.ndarray:
    w = _WINDOW_CACHE.get(n)
    if w is None:
        w = np.hanning(n).astype(np.float32)
        _WINDOW_CACHE[n] = w
    return w


def compute_bands(samples: np.ndarray, sample_rate: int = SAMPLE_RATE) -> tuple[float, float, float]:
    if samples.size == 0:
        return (0.0, 0.0, 0.0)
    arr = np.nan_to_num(samples.astype(np.float32, copy=False))
    if float(np.max(np.abs(arr))) < 1e-6:
        return (0.0, 0.0, 0.0)

    windowed = arr * _hann(arr.size)
    spectrum = np.abs(np.fft.rfft(windowed))
    # Normalize by half window sum so amplitude 1.0 sine peaks near ~1.0.
    scale = max(float(np.sum(_hann(arr.size))) * 0.5, 1e-6)
    mags = spectrum / scale
    freqs = np.fft.rfftfreq(arr.size, d=1.0 / float(sample_rate))

    out: list[float] = []
    for lo, hi in BANDS:
        mask = (freqs >= lo) & (freqs < hi)
        if not np.any(mask):
            out.append(0.0)
            continue
        peak = float(np.max(mags[mask]))
        # Higher dynamic contrast: quiet parts stay low, real beats punch high.
        val = min(1.0, max(0.0, (peak * 10.5) ** 0.88))
        if val < 0.03:
            val = 0.0
        out.append(round(val, 4))
    return (out[0], out[1], out[2])


def _smooth(prev: float, target: float, attack: float = 0.68, release: float = 0.22) -> float:
    k = attack if target > prev else release
    return prev + (target - prev) * k


def main() -> int:
    cmd = [
        "pw-record",
        "--raw",
        "-P", "{ stream.capture.sink=true }",
        "--format", "f32",
        "--rate", str(SAMPLE_RATE),
        "--channels", "1",
        "-",
    ]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)

    def _stop(_signum: int, _frame: object) -> None:
        if proc.poll() is None:
            proc.terminate()
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    b = m = t = 0.0
    try:
        assert proc.stdout is not None
        while True:
            raw = proc.stdout.read(CHUNK_BYTES)
            if not raw or len(raw) < CHUNK_BYTES:
                break
            samples = np.frombuffer(raw, dtype=np.float32)
            nb, nm, nt = compute_bands(samples, SAMPLE_RATE)
            b = _smooth(b, nb)
            m = _smooth(m, nm)
            t = _smooth(t, nt)
            sys.stdout.write(f"{b:.3f} {m:.3f} {t:.3f}\n")
            sys.stdout.flush()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    finally:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=1.0)
            except subprocess.TimeoutExpired:
                proc.kill()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
