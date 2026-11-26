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
# shadow-corner.tga: a window shadow's top-left corner, 64x64, mirrored for
# the other three. The window's rounded corner sits at the image's
# bottom-right; the shadow fades out from there like EllesmereUI's panel
# shadow, measured from its background art (drawn there at 1:1): distance
# from the frame edge in px -> alpha (0-255). It covers 48px past the edge
# plus the 6px corner radius, and eases to zero over its last 8px (where
# theirs is already under 7%). The straight edges are drawn in game as
# gradients with the same values (UI/Style.lua).
import math
EUI_SHADOW = [(0, 85), (4, 75), (9, 58), (14, 49), (19, 42), (24, 36), (29, 31), (34, 25),
              (39, 21), (44, 17), (49, 13), (54, 10), (59, 7), (64, 5), (69, 3), (74, 2),
              (79, 1), (84, 0)]
SPREAD, CORNER_R = 48, 6
def eui_alpha(d):
    for (d0, a0), (d1, a1) in zip(EUI_SHADOW, EUI_SHADOW[1:]):
        if d <= d1:
            a = a0 + (a1 - a0) * (d - d0) / (d1 - d0)
            return a * max(0.0, 1 - max(0.0, d - (SPREAD - 8)) / 8)
    return 0
def corner_alpha(x, y):
    extent = SPREAD + CORNER_R        # the image covers this many units
    scale = extent / 64
    ux, uy = (64 - x - 0.5) * scale, (64 - y - 0.5) * scale  # distance from the inner corner
    r = math.hypot(ux, uy) - CORNER_R
    return 85 if r <= 0 else eui_alpha(r)
write_tga(f"{OUT}/shadow-corner.tga", [round(corner_alpha(x, y)) for y in range(64) for x in range(64)])

print("Wrote", OUT)
