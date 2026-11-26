#!/usr/bin/env python3
"""Draws the rounded-corner images in Media/Corners.

fill-<corner>.tga: a white quarter disk, the curve toward that corner.
inv-<corner>.tga:  the inverse (white outside the disk), used as a mask to cut
                   the inner disk out of a filled one, leaving the 1px ring.

They're white so the game can tint them to any colour. 32x32 texels with
anti-aliased edges (16 samples per texel); the game scales them to the corner
radius. Run from the repo root: python3 scripts/make-corners.py
"""
import os
import struct

SIZE = 32
SAMPLES = 4  # per axis, so 16 per texel
OUT = "Media/Corners"

def coverage(x, y, corner):
    """Share of texel (x, y) inside the quarter disk for this corner."""
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px = x + (sx + 0.5) / SAMPLES
            py = y + (sy + 0.5) / SAMPLES
            # The disk's centre is the corner of the image opposite the curve.
            cx = SIZE if corner in ("tl", "bl") else 0
            cy = SIZE if corner in ("tl", "tr") else 0
            if (px - cx) ** 2 + (py - cy) ** 2 <= SIZE ** 2:
                inside += 1
    return inside / (SAMPLES * SAMPLES)

def write_tga(path, alphas):
    """32-bit uncompressed TGA, top-left origin, white with the given alpha."""
    size = int(len(alphas) ** 0.5)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    with open(path, "wb") as f:
        f.write(header)
        for a in alphas:
            f.write(bytes((255, 255, 255, a)))

def rounded_rect_coverage(x, y, size, radius):
    """Share of texel (x, y) inside a size x size square with rounded corners."""
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px = x + (sx + 0.5) / SAMPLES
            py = y + (sy + 0.5) / SAMPLES
            cx = min(max(px, radius), size - radius)
            cy = min(max(py, radius), size - radius)
            if (px - cx) ** 2 + (py - cy) ** 2 <= radius ** 2:
                inside += 1
    return inside / (SAMPLES * SAMPLES)

os.makedirs(OUT, exist_ok=True)
for corner in ("tl", "tr", "bl", "br"):
    cov = [coverage(x, y, corner) for y in range(SIZE) for x in range(SIZE)]
    write_tga(f"{OUT}/fill-{corner}.tga", [round(c * 255) for c in cov])
    write_tga(f"{OUT}/inv-{corner}.tga", [round((1 - c) * 255) for c in cov])
# rounded-mask.tga: a white square with corners rounded at 1/8 of its size,
# a mask for item icons (3.5px corners at 28px).
cov = [rounded_rect_coverage(x, y, SIZE, SIZE / 8) for y in range(SIZE) for x in range(SIZE)]
write_tga(f"{OUT}/rounded-mask.tga", [round(c * 255) for c in cov])
# shadow.tga: a soft drop shadow for windows, 64x64, drawn 9-sliced around a
# window with 24-texel margins. Inside a rounded rect inset 16 texels it's
# solid (hidden under the window); outside, it fades out over ~16 texels.
import math
def shadow_alpha(x, y):
    inset, radius, spread = 16, 6, 7.0
    px, py = x + 0.5, y + 0.5
    cx = min(max(px, inset + radius), 64 - inset - radius)
    cy = min(max(py, inset + radius), 64 - inset - radius)
    d = math.hypot(px - cx, py - cy) - radius
    return 1.0 if d <= 0 else math.exp(-(d / spread) ** 2)
write_tga(f"{OUT}/shadow.tga", [round(shadow_alpha(x, y) * 255) for y in range(64) for x in range(64)])

print("Wrote", OUT)
