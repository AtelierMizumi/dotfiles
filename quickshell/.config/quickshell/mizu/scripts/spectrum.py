#!/usr/bin/env python3
"""Spectrum of what the speakers play: one line per frame, 32 bands then bass then beat (0/1).

Captures ONLY the default output sink's monitor via PipeWire (`stream.capture.sink=true`),
never the microphone. Prints nothing while audio is silent so the shell can sleep.
"""
import os
import shutil
import subprocess
import sys

try:
    import numpy as np
except ImportError:
    sys.exit(0)

if not shutil.which("pw-record"):
    sys.exit(0)

RATE, HOP, WIN, BANDS = 48000, 800, 4096, 32
edges = np.geomspace(45, 14000, BANDS + 1) / RATE * WIN
window = np.hanning(WIN)

# For the nested test shell: made-up music, so that nothing touches the sound system.
DEMO = """
import math, struct, sys, time
n = 0
while True:
    beat = 0.5 + 0.5 * math.sin(n * 0.13)
    sys.stdout.buffer.write(b"".join(struct.pack("<h", int(6000 * beat * (math.sin((n * 800 + i) * 0.011) + math.sin((n * 800 + i) * 0.13)))) for i in range(800)))
    sys.stdout.buffer.flush()
    n += 1
    time.sleep(1 / 60)
"""

command = [sys.executable, "-c", DEMO] if os.environ.get("MIZU_SPECTRUM_DEMO") else [
    "pw-record",
    "-P",
    "{ stream.capture.sink=true }",
    "--rate",
    str(RATE),
    "--channels",
    "1",
    "--format",
    "s16",
    "--latency",
    "16ms",
    "--raw",
    "-",
]

rec = subprocess.Popen(
    command,
    stdout=subprocess.PIPE,
    stderr=subprocess.DEVNULL,
)

try:
    buf = np.zeros(WIN)
    level = np.zeros(BANDS)
    top = 0.02
    slowbass = 0.0
    lastbeat = -99
    quiet = 0
    n = 0
    while chunk := rec.stdout.read(HOP * 2):
        hop = np.frombuffer(chunk[: len(chunk) // 2 * 2], np.int16) / 32768.0
        n += 1
        buf = np.concatenate([buf[len(hop) :], hop])
        quiet = quiet + 1 if np.abs(hop).max() < 1e-4 else 0
        if quiet > 90:
            continue
        mag = np.abs(np.fft.rfft(buf * window)) / WIN * 4
        raw = np.array(
            [mag[int(a) : max(int(a) + 1, int(np.ceil(b)))].max() for a, b in zip(edges, edges[1:])]
        )
        raw *= np.linspace(0.85, 4.2, BANDS)
        top = max(top * 0.988, float(raw.max()), 0.0025)
        want = np.clip(raw / top, 0, 1) ** 0.52
        level = np.where(want > level, level + (want - level) * 0.85, level * 0.78)
        bass = float(level[:5].mean())
        beat = int(bass > slowbass * 1.18 + 0.05 and n - lastbeat > 15)
        lastbeat = n if beat else lastbeat
        slowbass += (bass - slowbass) * 0.08
        print(" ".join(f"{v:.3f}" for v in level), f"{bass:.3f}", beat, flush=True)
finally:
    rec.terminate()
    try:
        rec.wait(timeout=1)
    except subprocess.TimeoutExpired:
        rec.kill()
