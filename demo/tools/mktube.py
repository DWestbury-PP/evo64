#!/usr/bin/env python3
"""Draw the left half of the vacuum tube as multicolour characters; the demo mirrors it.
usage: mktube.py OUT.bin [PREVIEW.png]
5 x 16 characters, 20 x 128 double-wide pixels. Colours: 0 black, 1 dim glow, 2 bright glow, 3 glass"""
import math, sys
W, H = 20, 128
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
def radius(y):                                   # half width of the glass at line y, in double pixels
    if y < 4: return 0
    if y < 8: return 2.2                         # tip
    if y < 36: return 2.2 + 13.8 * math.sqrt(1 - ((36 - y) / 28) ** 2)
    if y < 92: return 16
    if y < 104: return 16 - (y - 92) * .25
    return 0
px = [[0] * W for _ in range(H)]
for y in range(H):
    r = radius(y)
    for x in range(W):                           # x = distance from the axis
        c = 0
        if r and x < r:
            d = math.hypot((x + .5) * 1.9, (y - 64) * .72)
            glow = max(0, 1.95 - d / 17) * 16    # 0-28: black, dim, bright
            level, part = divmod(min(int(glow), 31), 16)
            c = level + (BAYER[y % 4][x % 4] < part)
            if 40 <= y < 90:
                if 9 <= x < 11: c = 0            # the anode around the heater
                if x == 5 and y % 4 < 2: c = 0   # grid wires
                if x < 2: c = 2                  # heater
            if y in (38, 39, 90, 91) and x < 12: c = 3
            inner = radius(y + 1 if y < 36 else y - 1)
            if x >= min(r, inner or r) - 1.05 or y < 8 or (y < 36 and x >= radius(y - 1)): c = 3
            if 12 <= x < 13 and 34 < y < 52: c = 3      # reflection
        if 104 <= y < 116 and x < 15: c = 3 if y in (104, 105, 114, 115) or x == 14 or y % 4 == 1 else 0
        if 116 <= y < 124 and x in (2, 3, 7, 8, 12, 13): c = 3
        px[y][x] = c
out = bytearray()
for cy in range(16):
    for cx in range(5):                          # from the edge to the axis
        for r in range(8):
            out.append(sum(px[cy*8 + r][W - 1 - (cx*4 + i)] << (6 - 2*i) for i in range(4)))
open(sys.argv[1], "wb").write(out)
if len(sys.argv) > 2:
    from PIL import Image
    pal = [(0, 0, 0), (150, 70, 20), (255, 230, 90), (110, 220, 210)]
    im = Image.new("RGB", (80, 128))
    for y in range(H):
        for x in range(W):
            for k in (2*x, 2*x + 1): im.putpixel((40 + k, y), pal[px[y][x]]); im.putpixel((39 - k, y), pal[px[y][x]])
    im.resize((480, 768), 0).save(sys.argv[2])
