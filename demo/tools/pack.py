#!/usr/bin/env python3
"""Pack a C64 program for the cartridge. usage: pack.py IN.prg OUT.bin
Unpacked by src/cart.asm. Stream of tokens:
  $00           end
  $01-$7e       that many literal bytes follow
  $7f lo hi     move the output forward over zeros (the RAM is cleared first)
  $80-$ff o     copy (token & $3f) + 2 bytes; bit 6 clear: from 1-256 bytes back (o + 1),
                bit 6 set: a high byte follows o"""
import sys

data = open(sys.argv[1], "rb").read()[2:]
n = len(data)
gaps, i = {}, 0                                 # long runs of zeros are skipped
while i < n:
    if data[i] == 0:
        j = i
        while j < n and data[j] == 0: j += 1
        if j - i >= 256: gaps[i] = j
        i = j
    else: i += 1
starts = sorted(gaps); inside = bytearray(n)
for a in starts: inside[a:gaps[a]] = b"\1" * (gaps[a] - a)
seen, best = {}, [[] for _ in range(n)]         # candidate matches per position
for i in range(n):
    if inside[i] or i + 2 > n: continue
    key = data[i:i+2]; found = {}
    for p in reversed(seen.get(key, [])[-600:]):
        l = 2
        while l < 65 and i + l < n and not inside[i+l] and not inside[p+l] and data[p+l] == data[i+l]: l += 1
        near = i - p <= 256
        if l > found.get(near, (0,))[0]: found[near] = (l, i - p)
        if l == 65: break
    best[i] = list(found.values()); seen.setdefault(key, []).append(i)
cost, step = [0] * (n + 1), [None] * (n + 1)    # cheapest way from each position to the end
for i in range(n - 1, -1, -1):
    if i in gaps: cost[i], step[i] = cost[gaps[i]] + 3, ("gap", gaps[i] - i); continue
    if inside[i]: cost[i] = 1 << 30; continue
    c, s = 1 << 30, None
    for l in range(1, 127):
        if i + l > n or (i + l < n and inside[i+l] and i + l not in gaps): break
        if cost[i+l] + l + 1 < c: c, s = cost[i+l] + l + 1, ("lit", l)
        if i + l in gaps: break
    for l, o in best[i]:
        for m in range(2, l + 1):
            k = cost[i+m] + (2 if o <= 256 else 3)
            if k < c: c, s = k, ("copy", m, o)
    cost[i], step[i] = c, s
out, i = bytearray(), 0
while i < n:
    s = step[i]
    if s[0] == "gap": out += bytes([0x7f, s[1] & 255, s[1] >> 8]); i += s[1]
    elif s[0] == "lit": out += bytes([s[1]]) + data[i:i+s[1]]; i += s[1]
    else:
        o = s[2] - 1
        out += bytes([0x80 | s[1] - 2, o]) if s[2] <= 256 else bytes([0xc0 | s[1] - 2, o & 255, o >> 8]); i += s[1]
out.append(0)
# check by unpacking
q, r = 0, bytearray()
while out[q]:
    t = out[q]; q += 1
    if t == 0x7f: r += bytes(out[q] | out[q+1] << 8); q += 2
    elif t < 0x80: r += out[q:q+t]; q += t
    else:
        o = out[q] + 1; q += 1
        if t & 0x40: o += out[q] << 8; q += 1
        for _ in range((t & 0x3f) + 2): r.append(r[-o])
if bytes(r) != data: sys.exit("pack.py: verification failed")
open(sys.argv[2], "wb").write(out)
print(f"packed: {n - sum(gaps[a] - a for a in gaps)} -> {len(out)} bytes")
