#!/usr/bin/env python3
"""Draws packaging/icon/voorouder.png: a fan of generations on the app's
green, as the fan chart draws ancestors. Run: python3 tool/app_icon.py"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

S = 1024  # drawn large, then made smaller for smooth edges
GREEN = (61, 107, 86, 255)
PAPER = (252, 251, 248, 255)
TINTS = [(227, 234, 242, 255), (243, 228, 230, 255)]

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([40, 40, S - 40, S - 40], radius=200, fill=GREEN)

cx, cy = S / 2, S * 0.70
rings = [(0, 120), (135, 250), (265, 380)]
gap = 2.2  # degrees between segments
# Outermost first: each ring is cut from the half disc that the green
# beneath the next ring in leaves.
for g in reversed(range(len(rings))):
    r0, r1 = rings[g]
    if g == 0:
        d.pieslice([cx - r1, cy - r1, cx + r1, cy + r1], 180, 360, fill=PAPER)
        continue
    count = 2 ** g
    for i in range(count):
        a0 = 180 + i * 180 / count + gap / 2
        a1 = 180 + (i + 1) * 180 / count - gap / 2
        d.pieslice([cx - r1, cy - r1, cx + r1, cy + r1], a0, a1, fill=TINTS[i % 2])
    d.pieslice([cx - r0, cy - r0, cx + r0, cy + r0], 180, 360, fill=GREEN)
# The ground line.
d.rectangle([cx - 380, cy + 18, cx + 380, cy + 34], fill=PAPER)

out = Path(__file__).resolve().parent.parent / "packaging/icon/voorouder.png"
img.resize((512, 512), Image.LANCZOS).save(out)
print(out)
