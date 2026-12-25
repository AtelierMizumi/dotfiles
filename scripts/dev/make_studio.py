"""Makes the OnePlus phone's studio.hdr: the room its metal reflects (soft boxes, dark gaps, a pale floor).

Usage: make_studio.py <out.hdr>   (the shell's is assets/images/studio.hdr)
"""
import sys

import numpy as np
W, H = 256, 128
u, v = np.meshgrid((np.arange(W) + .5) / W * 360 - 180, 90 - (np.arange(H) + .5) / H * 180)
L = np.interp(v, [-90, -25, 0, 35, 90], [.34, .42, .60, .85, 1.15])
def box(c, half, lo, hi, amp, soft=5):
    d = np.abs((u - c + 180) % 360 - 180)
    a = np.clip((half - d) / soft + .5, 0, 1); b = np.clip((v - lo) / soft + .5, 0, 1) * np.clip((hi - v) / soft + .5, 0, 1)
    return amp * a * b
for c, half, amp in [(0, 40, .5), (90, 24, .8), (-90, 24, .8), (145, 26, 1.1), (-145, 26, 1.1), (180, 8, .5)]: L = L + box(c, half, -40, 60, amp)
for c in (-62, 62, -112, 112): L = L * (1 - box(c, 5, -70, 48, .9, 4))      # dark gaps: the lines along the metal
L = L * (1 - box(0, 200, 44, 55, .93, 4))                                    # and the black band its corners pick up
L = L + box(25, 60, 62, 88, 2.0, 8)
rgb = np.stack([L * .985, L * .995, L * 1.02], -1)
m = rgb.max(-1); e = np.ceil(np.log2(np.maximum(m, 1e-9))); f = 256 / 2.0 ** e
out = np.concatenate([np.clip(rgb * f[..., None], 0, 255), (e + 128)[..., None]], -1).astype(np.uint8)
open(sys.argv[1], "wb").write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (H, W) + out.tobytes())
