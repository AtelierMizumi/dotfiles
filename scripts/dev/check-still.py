#!/usr/bin/env python3
"""Did anything in the bar move while only its data changed?

usage: check-still.py <samples.jsonl> [--centre-fits]

Every line is what `ipc call barprobe geometry` printed. Fails (exit 1) when a rect that was in the first sample is missing
later, a new one appears, or one differs by more than 0.01 px.

--centre-fits: the centre island may take another width (it fits the song and the notification it shows). Then it must stay in
the middle of the screen and 12 px clear of its neighbours, and everything else must stand still as before.
"""

import json
import sys


def rects(line):
    return {f"{bar['screen']}/{name}": tuple(rect) for bar in json.loads(line) for name, rect in bar["rects"].items()}


def crowded(sample):
    """What is wrong with a centre island that has moved."""
    found = []
    for name, (x, _, width, _) in sample.items():
        screen, _, part = name.partition("/")
        if part != "center":
            continue
        left, right, mark = (sample.get(f"{screen}/{n}") for n in ("left", "right", "privacy"))
        end = min(r[0] for r in (right, mark) if r)
        if x - (left[0] + left[2]) < 12 - 0.01 or end - (x + width) < 12 - 0.01:
            found.append(f"{name} at {x}..{x + width} is too near its neighbours")
        if abs((left[0] + right[0] + right[2]) / 2 - (x + width / 2)) > 1:
            found.append(f"{name} at {x}..{x + width} is not in the middle")
    return found


def main(argv):
    fits = "--centre-fits" in argv
    argv = [a for a in argv if a != "--centre-fits"]
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 64
    with open(argv[1], encoding="utf-8") as handle:
        samples = [rects(line) for line in handle if line.strip()]
    if len(samples) < 2 or not samples[0]:
        print("too few samples to say anything")
        return 2
    if fits:
        wrong = [w for s in samples for w in crowded(s)]
        if wrong:
            print("\n".join(sorted(set(wrong))))
            return 1
        print("centre island: " + ", ".join(str(w) for w in sorted({r[2] for s in samples for n, r in s.items() if n.endswith("/center")})) + " px")
        samples = [{n: r for n, r in s.items() if not n.partition("/")[2].startswith("center")} for s in samples]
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
