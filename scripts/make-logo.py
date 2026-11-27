#!/usr/bin/env python3
"""Draw Lewt's logo (for CurseForge and other listings): assets/logo.png.

Lewt's own look: the dark panel surface with its faint light border, a bold
bronze "L" and a small loot gem in the accent colour (#DCA77F). Shapes are
signed distance fields, so every edge is anti-aliased without extra tools.
Run: python3 scripts/make-logo.py
"""
import math
import os
import struct
import zlib

SIZE = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "logo.png")

SURFACE_TOP = (0x1A, 0x16, 0x12)
SURFACE_BOTTOM = (0x0B, 0x0A, 0x08)
BRONZE = (0xDC, 0xA7, 0x7F)
GEM = (0xF2, 0xCF, 0xAE)        # a lighter bronze, so the gem reads apart
GEM_SHADE = (0xB9, 0x86, 0x60)  # its lower facet
SHIFT = 18  # the mark spans x 152-396 (centre 274): move it to the tile's 256


def box(px, py, cx, cy, hx, hy, r):
    """Distance to a rounded box (centre, half sizes, corner radius)."""
    qx, qy = abs(px - cx) - hx + r, abs(py - cy) - hy + r
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r


def diamond(px, py, cx, cy, h, r):
    """Distance to a square turned 45 degrees (half diagonal h), rounded."""
    x, y = (px - cx), (py - cy)
    u, v = (x + y) / math.sqrt(2), (y - x) / math.sqrt(2)
    s = h / math.sqrt(2)
    return box(u, v, 0, 0, s, s, r)


def cover(d):
    """Signed distance -> pixel coverage (1px soft edge)."""
    return max(0.0, min(1.0, 0.5 - d))


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def pixel(x, y):
    px, py = x + 0.5, y + 0.5
    # The tile: a rounded square, as an app icon.
    tile = box(px, py, 256, 256, 248, 248, 96)
    alpha = cover(tile)
    if alpha == 0:
        return (0, 0, 0, 0)
    colour = mix(SURFACE_TOP, SURFACE_BOTTOM, py / SIZE)
    # A faint light border just inside the edge, as Lewt's panels have.
    ring = cover(abs(tile + 6) - 2)
    colour = mix(colour, (255, 255, 255), 0.10 * ring)
    # The L and gem together sit centred on the tile (their combined
    # bounds), so the mark is shifted left of the L's own centre.
    mx = px + SHIFT
    # The L: a stem and a foot.
    stem = box(mx, py, 196, 250, 44, 136, 16)
    foot = box(mx, py, 268, 342, 116, 44, 16)
    colour = mix(colour, BRONZE, cover(min(stem, foot)))
    # The gem, tucked into the L's corner, two facets.
    gem = diamond(mx, py, 334, 196, 62, 8)
    facet = GEM if py < 196 else GEM_SHADE
    colour = mix(colour, facet, cover(gem))
    return (*[round(c) for c in colour], round(alpha * 255))


def write_png(path, width, height, rows):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + bytes(v for p in row for v in p) for row in rows)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


rows = [[pixel(x, y) for x in range(SIZE)] for y in range(SIZE)]
write_png(OUT, SIZE, SIZE, rows)
print("Wrote", os.path.normpath(OUT))

# The in-game icon (the addon list and the AddOns button, via Lewt.toc's
# IconTexture): the same logo at 64x64, each pixel the average of an 8x8
# block of the large one, as a TGA the game can read.
ICON = 64
ICON_OUT = os.path.join(os.path.dirname(__file__), "..", "Media", "Icon.tga")
step = SIZE // ICON
icon = bytearray()
for y in range(ICON):
    for x in range(ICON):
        r = g = b = a = 0
        for yy in range(y * step, (y + 1) * step):
            for xx in range(x * step, (x + 1) * step):
                pr, pg, pb, pa = rows[yy][xx]
                r += pr * pa; g += pg * pa; b += pb * pa; a += pa
        n = step * step
        if a:
            icon += bytes((round(b / a), round(g / a), round(r / a), round(a / n)))  # BGRA
        else:
            icon += bytes((0, 0, 0, 0))
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, ICON, ICON, 32, 0x28)  # top-left origin
with open(ICON_OUT, "wb") as f:
    f.write(header + bytes(icon))
print("Wrote", os.path.normpath(ICON_OUT))
