#!/usr/bin/env python3
"""Did anything in the bar move while only its data changed?

usage: check-still.py <samples.jsonl>

Every line is what `ipc call barprobe geometry` printed. Fails (exit 1) when a rect that was in the first sample is missing
later, a new one appears, or one differs by more than 0.01 px.
"""

import json
import sys


def rects(line):
    return {f"{bar['screen']}/{name}": tuple(rect) for bar in json.loads(line) for name, rect in bar["rects"].items()}


def main(argv):
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 64
    with open(argv[1], encoding="utf-8") as handle:
        samples = [rects(line) for line in handle if line.strip()]
    if len(samples) < 2 or not samples[0]:
        print("too few samples to say anything")
        return 2
    first, moved = samples[0], {}
    for number, sample in enumerate(samples[1:], 2):
        for name in first.keys() | sample.keys():
            a, b = first.get(name), sample.get(name)
            if a is None or b is None or any(abs(p - q) > 0.01 for p, q in zip(a, b)):
                moved.setdefault(name, f"{name}: {a} became {b} in sample {number}")
    print(f"{len(samples)} samples of {len(first)} places: " + ("nothing moved" if not moved else f"{len(moved)} moved"))
    for text in sorted(moved.values()):
        print("  " + text)
    return 1 if moved else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
