#!/usr/bin/env python3
"""Look at a glass pane's edge, pixel by pixel.

usage: check-edges.py <with.png> <without.png> <x> <y> <width> <height> <radius> [corner power]

Compares a shot with the pane to the same shot without it. Fails (exit 1) when
- a pixel more than half a pixel outside the rounded border changed by more than 4 of 255 levels, or
- the middle of the pane is not blurred: without blur the first test would pass for nothing.
"""

import sys

from PIL import Image

LEVELS = 4
MARGIN = 6          # how far outside to look


def distance(px, py, x, y, w, h, r, n):
    """Signed distance from a pixel's centre to the rounded rectangle, as glass.frag has it; negative inside."""
    qx = abs(px + 0.5 - (x + w / 2)) - w / 2 + r
    qy = abs(py + 0.5 - (y + h / 2)) - h / 2 + r
    if min(qx, qy) <= 0:
        return max(qx, qy) - r
    k = (qx ** n + qy ** n) ** (1 / n)
    return (k - r) / (((qx / k) ** (n - 1)) ** 2 + ((qy / k) ** (n - 1)) ** 2) ** 0.5


def contrast(picture, box):
    """Mean difference between neighbours: the fine detail that blur removes."""
    part = picture.crop(box).convert("L")
    data, w = part.tobytes(), part.width
    steps = [abs(data[i] - data[i + 1]) for i in range(len(data) - 1) if (i + 1) % w]
    return sum(steps) / max(1, len(steps))


def main(argv):
    if len(argv) not in (8, 9):
        print(__doc__, file=sys.stderr)
        return 64
    with_pane, without = (Image.open(name).convert("RGB") for name in argv[1:3])
    x, y, w, h, r = map(float, argv[3:8])
    r = min(r, w / 2, h / 2)
    n = float(argv[8]) if len(argv) == 9 else 2.0
    if with_pane.size != without.size:
        print("the two pictures differ in size")
        return 2

    stray = []
    for py in range(max(0, int(y) - MARGIN), min(without.height, int(y + h) + MARGIN)):
        for px in range(max(0, int(x) - MARGIN), min(without.width, int(x + w) + MARGIN)):
            if distance(px, py, x, y, w, h, r, n) > 0.5:
                change = max(abs(a - b) for a, b in zip(with_pane.getpixel((px, py)), without.getpixel((px, py))))
                if change > LEVELS:
                    stray.append((change, px, py))

    inset = int(min(w, h) / 4)
    middle = (int(x) + inset, int(y) + inset, int(x + w) - inset, int(y + h) - inset)
    before, after = contrast(without, middle), contrast(with_pane, middle)
    blurred = before > 1 and after <= before / 4

    print(f"detail behind the pane {before:.2f}, through it {after:.2f}: {'blurred' if blurred else 'not blurred'}")
    print(f"{len(stray)} changed pixels outside the border" + (f", worst {max(stray)}" if stray else ""))
    return 0 if blurred and not stray else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
