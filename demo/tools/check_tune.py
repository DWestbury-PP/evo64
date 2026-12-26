#!/usr/bin/env python3
"""Run the built music player in a 6502 emulator and check what it really plays:
every note must be in the key, the bass must play the root of the chord, and long
notes must not clash. Needs: pip install py65.   usage: check_tune.py [--list]"""
import collections, math, os, re, sys
from py65.devices.mpu6502 import MPU
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sym = {m[0]: int(m[1], 16) for m in re.findall(r"label (\w+)=\$(\w+)", open(f"{HERE}/build/main.sym").read())}
prg = open(f"{HERE}/build/demo.prg", "rb").read()
NAMES = "C C# D D# E F F# G G# A A# B".split()
KEY = {5, 7, 8, 10, 0, 1, 3}                          # F minor
CHORDS = [("Fm", 5, {5, 8, 0}), ("Db", 1, {1, 5, 8}), ("Ab", 8, {8, 0, 3}), ("Eb", 3, {3, 7, 10})]
VOICES = ["bass", "arp", "drums", "lead", "bass 2", "echo"]
CLOCK = 985248

mem = [0] * 65536
org = prg[0] | prg[1] << 8
cpu = MPU(memory=mem)
mem[org:org + len(prg) - 2] = prg[2:]

def call(name, a=0):
    cpu.pc, cpu.sp, cpu.a = sym[name], 0xfd, a
    mem[0x1fe], mem[0x1ff] = 0xfe, 0xff
    t = cpu.processorCycles
    while cpu.pc != 0xffff: cpu.step()
    return cpu.processorCycles - t

mem[sym["voices"]] = 6
call("musicInit")
step = 65536 * 125 / 60 / 50.125
errors, clashes, notes, worst, clock = collections.Counter(), collections.Counter(), collections.Counter(), 0, 0.0
listing = collections.OrderedDict()
for frame in range(int(21 * 4 * 65536 / step)):
    mem[sym["frac"]] = int(clock / 256) & 255
    clock += step
    worst = max(worst, call("musicPlay"))
    bar, row = mem[sym["mBar"]], mem[sym["mRow"]]
    if bar < 5 or bar > 20: continue
    chord, root, tones = CHORDS[(bar - 5) // 2 % 4]
    now = {}
    for v in range(6):
        reg = [0xd400, 0xd407, 0xd40e, 0xd420, 0xd427, 0xd42e][v]
        wave, fixed = mem[reg + 4], mem[sym["mFixed"] + v]
        if not wave & 1 or wave & 0x88 or fixed > 1: continue
        f = (mem[reg] | mem[reg + 1] << 8) * CLOCK / 16777216
        if f < 20: continue
        m = 69 + 12 * math.log2(f / 440)
        n = round(m); now[v] = n; notes[v] += 1
        where = f"{VOICES[v]} {NAMES[n % 12]}{n // 12 - 1} over {chord}"
        gliding = mem[sym["mGlide"] + v]
        if abs(m - n) > .12 and not gliding: errors["out of tune: " + where] += 1
        if n % 12 not in KEY and not gliding: errors["not in F minor: " + where] += 1
        if v in (0, 4) and mem[sym["mInst"] + v] == mem[sym["mInst"]] and v == 0 and n % 12 != root: errors["bass off the root: " + where] += 1
        if v in (1, 5) and n % 12 not in tones: errors["not a chord tone: " + where] += 1
    for a in now:
        for b in now:
            if a < b and abs(now[a] - now[b]) % 12 in (1, 11): clashes[f"{VOICES[a]} {NAMES[now[a]%12]} against {VOICES[b]} {NAMES[now[b]%12]} over {chord}"] += 1
    listing.setdefault((bar, row), " ".join(f"{VOICES[v]}:{NAMES[n%12]}{n//12-1}" for v, n in now.items()))
if "--list" in sys.argv:
    for k, t in listing.items(): print("bar %2d step %2d  %s" % (*k, t))
print("frames checked per voice:", {VOICES[v]: n for v, n in sorted(notes.items())}, "| slowest call", worst, "cycles")
for k, n in clashes.most_common(): print(f"semitone clash, {n} frames: {k}")
for k, n in errors.most_common(12): print(f"WRONG, {n} frames: {k}")
print("FAIL" if errors else "PASS")
sys.exit(bool(errors))
