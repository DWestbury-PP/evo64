#!/usr/bin/env python3
"""Rasterise the EVO64 logo into C64 characters (no dependencies).
usage: mklogo.py OUTDIR  -> logo_chars.bin, logo_map.bin"""
import math, sys

CW, CH = 22, 6                       # size in characters
W, H = CW * 8, CH * 8


def rrect(x, y, x0, y0, x1, y1, r):  # rounded rectangle
    dx = max(x0 + r - x, 0, x - (x1 - r)); dy = max(y0 + r - y, 0, y - (y1 - r))
    return x0 <= x <= x1 and y0 <= y <= y1 and math.hypot(dx, dy) <= r


def seg(x, y, ax, ay, bx, by, w):    # thick line
    t = max(0, min(1, ((x-ax)*(bx-ax) + (y-ay)*(by-ay)) / ((bx-ax)**2 + (by-ay)**2)))
    return math.hypot(x - ax - t*(bx-ax), y - ay - t*(by-ay)) <= w


def ink(x, y):
    # E: a rounded slab with two slots cut from the right
    if x < 54:
        slot = x > 12 and (11 < y < 19 or 29 < y < 37)
        return rrect(x, y, 1, 1, 64, 47, 10) and x < 52 and not slot
    # V
    if x < 112:
        if y < 1 or y > 47: return False
        k = (y - 1) / 46
        outer = 54 + 23*k <= x <= 111 - 23*k
        inner = 67 + 21*k < x < 98 - 21*k and y < 34
        return outer and not inner
    # O with the 64 inside
    if rrect(x, y, 112, 1, 175, 47, 12):
        if not rrect(x, y, 121, 10, 166, 38, 6): return True
        w = 1.9
        six = [(139, 15, 129, 15), (129, 15, 127, 18), (127, 18, 127, 31), (127, 31, 129, 33),
               (129, 33, 138, 33), (138, 33, 140, 31), (140, 31, 140, 26), (140, 26, 138, 24), (138, 24, 127, 24)]
        four = [(156, 33, 156, 15), (156, 15, 147, 28), (147, 28, 161, 28)]
        return any(seg(x, y, *s, w) for s in six + four)
    return False


def main():
    px = [[sum(ink(x + (i+.5)/4, y + (j+.5)/4) for i in range(4) for j in range(4)) >= 8
           for x in range(W)] for y in range(H)]
    chars, cmap = [], []
    for cy in range(CH):
        for cx in range(CW):
            c = bytes(sum(px[cy*8+r][cx*8+b] << (7-b) for b in range(8)) for r in range(8))
            if c not in chars: chars.append(c)
            cmap.append(64 + chars.index(c))
    assert len(chars) <= 192, len(chars)
    out = sys.argv[1]
    open(f"{out}/logo_chars.bin", "wb").write(b"".join(chars))
    open(f"{out}/logo_map.bin", "wb").write(bytes(cmap))
    print(f"logo: {len(chars)} unique chars, {len(chars)*8 + len(cmap)} bytes")


main()
