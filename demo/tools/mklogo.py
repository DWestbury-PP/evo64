#!/usr/bin/env python3
"""Convert the logo pixel art (src/logo.txt) into C64 characters and sprites.
  #  letters, drawn with characters: white in the upper half, cyan in the lower
  %  letters with a sprite pixel on top: line dithering and the bevel
  o  the "64", characters that stay white
  +  a sprite pixel beside a letter: smooths the edge
The sprites are cyan over the white half and light blue over the cyan half.
usage: mklogo.py ART OUTDIR  -> logo_chars.bin, logo_map.bin, logo_colors.bin, logo_sprites.bin

Sprites: 8 across. Block b holds art lines 16b to 16b+20, each stored at sprite line
(y mod 21), so the pointers can be switched anywhere within a five-line window."""
import sys

CW, CH = 24, 8                       # size in characters
FIRST = 64                           # first character code used

art, out = sys.argv[1:]
rows = open(art).read().split()
if len(rows) != CH * 8 or any(len(r) != CW * 8 for r in rows):
    sys.exit(f"{art}: expected {CW*8}x{CH*8} pixels")
if set(rows[63]) & set("+%"):
    sys.exit("the sprites cover 63 lines: no shading on the last one")

def bits(y, x, ink):                 # eight pixels as a byte
    return sum((rows[y][x + i] in ink) << (7 - i) for i in range(8)) if y < len(rows) else 0

chars, cmap, colors = [], [], []
for cy in range(CH):
    for cx in range(CW):
        cell = bytes(bits(cy*8 + r, cx*8, "#%o") for r in range(8))
        used = {rows[cy*8 + r][cx*8 + i] for r in range(8) for i in range(8)}
        if "o" in used and used & set("#%"):
            sys.exit(f"character {cx},{cy} mixes the 64 with the letters: one colour only")
        colors.append(1 if cy < CH // 2 or "o" in used else 3)
        if cell not in chars:
            chars.append(cell)
        cmap.append(FIRST + chars.index(cell))
if len(chars) > 256 - FIRST:
    sys.exit(f"{len(chars)} unique characters, only {256 - FIRST} fit")
sprites = bytearray()
for b in range(4):
    for s in range(8):
        spr = bytearray(64)
        for y in range(16*b, 16*b + 21):
            for i in range(3):
                spr[(y % 21)*3 + i] = bits(y, s*24 + i*8, "+%")
        sprites += spr
open(f"{out}/logo_chars.bin", "wb").write(b"".join(chars))
open(f"{out}/logo_map.bin", "wb").write(bytes(cmap))
open(f"{out}/logo_colors.bin", "wb").write(bytes(colors))
open(f"{out}/logo_sprites.bin", "wb").write(sprites)
print(f"logo: {len(chars)} unique chars, {len(chars)*8 + len(cmap)} bytes, plus {len(sprites)} bytes of sprites")
