#!/usr/bin/env python3
"""Convert the logo pixel art (src/logo.txt, # = ink) into C64 characters.
usage: mklogo.py ART OUTDIR  -> logo_chars.bin, logo_map.bin"""
import sys

CW, CH = 22, 6                       # size in characters
FIRST = 64                           # first character code used

art, out = sys.argv[1:]
rows = open(art).read().split()
if len(rows) != CH * 8 or any(len(r) != CW * 8 for r in rows):
    sys.exit(f"{art}: expected {CW*8}x{CH*8} pixels")
chars, cmap = [], []
for cy in range(CH):
    for cx in range(CW):
        cell = bytes(int("".join("01"[p == "#"] for p in rows[cy*8+r][cx*8:cx*8+8]), 2) for r in range(8))
        if cell not in chars:
            chars.append(cell)
        cmap.append(FIRST + chars.index(cell))
if len(chars) > 256 - FIRST:
    sys.exit(f"{len(chars)} unique characters, only {256 - FIRST} fit")
open(f"{out}/logo_chars.bin", "wb").write(b"".join(chars))
open(f"{out}/logo_map.bin", "wb").write(bytes(cmap))
print(f"logo: {len(chars)} unique chars, {len(chars)*8 + len(cmap)} bytes")
