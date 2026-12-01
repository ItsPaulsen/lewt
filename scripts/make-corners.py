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
# The glyphs (×, ↙, ›) share one stroke: 3.5 texels wide, about 1.3px at 12px.
STROKE = 1.75  # half-width, texels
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
# bottom-right; the shadow fades out from there: a light edge (22% at the
# frame, gone by 24px), tuned by eye against EllesmereUI in game. The
# straight edges are drawn in game as gradients with the same stops
# (SHADOW_STOPS in UI/Style.lua): keep the two in step.
import math
SHADOW_STOPS = [(0, 56), (6, 36), (12, 20), (18, 8), (24, 0)]
SPREAD, CORNER_R = 24, 3  # CORNER_R follows the panels' corner radius
def stop_alpha(d):
    for (d0, a0), (d1, a1) in zip(SHADOW_STOPS, SHADOW_STOPS[1:]):
        if d <= d1:
            return a0 + (a1 - a0) * (d - d0) / (d1 - d0)
    return 0
def corner_alpha(x, y):
    scale = (SPREAD + CORNER_R) / 64          # units per texel
    ux, uy = (64 - x - 0.5) * scale, (64 - y - 0.5) * scale
    r = math.hypot(ux, uy) - CORNER_R
    return SHADOW_STOPS[0][1] if r <= 0 else stop_alpha(r)
write_tga(f"{OUT}/shadow-corner.tga", [round(corner_alpha(x, y)) for y in range(64) for x in range(64)])

# cross.tga: a white ×, 32x32, both strokes in one image so a translucent
# tint never doubles up where they cross. Stroke STROKE, 4 texels in
# from the corners (at 12px: about 1.3px strokes).
def cross_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES
            if not (4 <= px <= 28 and 4 <= py <= 28):
                continue
            # distance to either diagonal
            d1 = abs(px - py) / math.sqrt(2)
            d2 = abs(px + py - 32) / math.sqrt(2)
            if min(d1, d2) <= STROKE:
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/cross.tga", [round(cross_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# arrow.tga: a white ↙, 32x32, the same stroke as the ×, for the browser's
# compact button beside it; flipped both ways for ↗. A shaft from the top
# right to the bottom left, its head two strokes along the edges it points to.
def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))

ARROW = [(24, 8, 9, 23), (9, 23, 9, 13), (9, 23, 19, 23)]
def arrow_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES
            if min(seg_dist(px, py, *seg) for seg in ARROW) <= STROKE:
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/arrow.tga", [round(arrow_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# chevron.tga: a white ›, 32x32, the same stroke as the ×, for the
# browser's breadcrumb (the font's › reads too small beside the names).
CHEVRON = [(12, 7, 21, 16), (21, 16, 12, 25)]
def chevron_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES
            if min(seg_dist(px, py, *seg) for seg in CHEVRON) <= STROKE:
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/chevron.tga", [round(chevron_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# reset.tga: a white reload arrow, 32x32, the same stroke, shaped as Tabler's
# "reload" icon (drawn on its 24-unit grid, scaled): a circle of radius 8
# open on the right, from just below it round to just above it, and a
# corner-shaped head at the top right (up from it, and left from it).
RELOAD_SCALE = 32 / 24
RELOAD_GAP = (-50.0, 7.5)  # degrees, y down: the opening on the right (its upper end a little shy of the head, so the two read apart when small)
RELOAD_HEAD = [(20, 4, 20, 9), (20, 9, 15, 9)]
def reload_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px = (x + (sx + 0.5) / SAMPLES) / RELOAD_SCALE
            py = (y + (sy + 0.5) / SAMPLES) / RELOAD_SCALE
            dx, dy = px - 12, py - 12
            angle = math.degrees(math.atan2(dy, dx))
            if RELOAD_GAP[0] < angle < RELOAD_GAP[1]:
                ends = [(12 + 8 * math.cos(math.radians(a)), 12 + 8 * math.sin(math.radians(a))) for a in RELOAD_GAP]
                d = min(math.hypot(px - ex, py - ey) for ex, ey in ends)
            else:
                d = abs(math.hypot(dx, dy) - 8)
            d = min([d] + [seg_dist(px, py, *seg) for seg in RELOAD_HEAD])
            if d * RELOAD_SCALE <= STROKE:
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/reset.tga", [round(reload_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# chevron-down.tga: the ›, turned to point down (▾), the same stroke, for
# the loot window's category switcher.
CHEVRON_DOWN = [(7, 12, 16, 21), (16, 21, 25, 12)]
def chevron_down_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES
            if min(seg_dist(px, py, *seg) for seg in CHEVRON_DOWN) <= STROKE:
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/chevron-down.tga", [round(chevron_down_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# gear.tga: a white cog, 32x32, for the loot window's settings: a ring with
# eight square-ended teeth and a hole, the ×'s weight.
def gear_alpha(x, y):
    inside = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES - 16, y + (sy + 0.5) / SAMPLES - 16
            r = math.hypot(px, py)
            a = math.degrees(math.atan2(py, px)) % 45
            tooth = abs(a - 22.5) > 22.5 - 9.5  # 8 teeth, 19 degrees wide
            if 5.0 <= r <= 10.5 or (tooth and 10.5 <= r <= 14.0):
                inside += 1
    return inside / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/gear.tga", [round(gear_alpha(x, y) * 255) for y in range(32) for x in range(32)])

# star.tga and star-fill.tga: a white five-point star, 32x32, for the
# wishlist: an outline (the same stroke as the ×) to star an item, and the
# same star filled once it's starred. Its points sit on a circle of 13, the
# inner corners at 0.45 of that, the top point straight up.
STAR = []
for k in range(10):
    r = 13 if k % 2 == 0 else 13 * 0.45
    a = math.radians(-90 + 36 * k)
    STAR.append((16 + r * math.cos(a), 16.8 + r * math.sin(a)))
STAR_EDGES = [(*STAR[k], *STAR[(k + 1) % 10]) for k in range(10)]

def in_star(px, py):
    inside = False
    for ax, ay, bx, by in STAR_EDGES:
        if (ay > py) != (by > py) and px < ax + (py - ay) * (bx - ax) / (by - ay):
            inside = not inside
    return inside

def star_alpha(x, y, filled):
    hits = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px, py = x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES
            edge = min(seg_dist(px, py, *e) for e in STAR_EDGES) <= STROKE
            if edge or (filled and in_star(px, py)):
                hits += 1
    return hits / (SAMPLES * SAMPLES)
write_tga(f"{OUT}/star.tga", [round(star_alpha(x, y, False) * 255) for y in range(32) for x in range(32)])
write_tga(f"{OUT}/star-fill.tga", [round(star_alpha(x, y, True) * 255) for y in range(32) for x in range(32)])

print("Wrote", OUT)
