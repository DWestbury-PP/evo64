#!/usr/bin/env python3
"""Run the built music player in a 6502 emulator and check what it really plays:
every note must be in the key, the bass must play the root of the chord, and long
notes must not clash. Needs: pip install py65.   usage: check_tune.py [--list] [--mono]"""
import collections, math, os, re, sys
from py65.devices.mpu6502 import MPU
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sym = {m[0]: int(m[1], 16) for m in re.findall(r"label (\w+)=\$(\w+)", open(f"{HERE}/build/main.sym").read())}
prg = open(f"{HERE}/build/demo.prg", "rb").read()
NAMES = "C C# D D# E F F# G G# A A# B".split()
KEY = {5, 7, 8, 10, 0, 1, 3}                          # F minor
CHORDS = {0: ("Fm", 5, {5, 8, 0}), 8: ("Dbmaj7", 1, {1, 5, 8, 0}), 3: ("Ab", 8, {8, 0, 3}),
          10: ("Eb", 3, {3, 7, 10}), 5: ("Bbm", 10, {10, 1, 5}), 7: ("C", 0, {0, 4, 7})}   # by the song's root table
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

BARS = sym["orderLo"] - sym["root"]
LOOP = int(re.search(r"SONG_LOOP *= *(\d+)", open(f"{HERE}/src/music.asm").read())[1])
LIFT = int(re.search(r"LIFT *= *(\d+)", open(f"{HERE}/src/music.asm").read())[1])
mono = "--mono" in sys.argv
mem[sym["voices"]] = 3 if mono else 6
call("musicInit")
step = 65536 * 125 / 60 / 50.125
notes_off = collections.Counter()
errors, clashes, notes, worst, clock = collections.Counter(), collections.Counter(), collections.Counter(), 0, 0.0
listing = collections.OrderedDict()
for frame in range(int(BARS * 4 * 65536 / step)):
    mem[sym["frac"]] = int(clock / 256) & 255
    clock += step
    worst = max(worst, call("musicPlay"))
    bar, row = mem[sym["mBar"]], mem[sym["mRow"]]
    if bar < 5 or bar >= BARS: continue
    chord, root, tones = CHORDS[mem[sym['root'] + bar]]
    now = {}
    for v in range(3 if mono else 6):
        reg = [0xd400, 0xd407, 0xd40e, 0xd420, 0xd427, 0xd42e][v]
        wave, fixed = mem[reg + 4], mem[sym["mFixed"] + v]
        steps = mem[sym["mMode"] + v] & 0x80             # chord voices and the scoop into lead notes
        if not wave & 1 or wave & 0x88 or fixed > 1 and not steps or steps and fixed == 255: continue
        f = (mem[reg] | mem[reg + 1] << 8) * CLOCK / 16777216
        if f < 20: continue
        m = 69 + 12 * math.log2(f / 440)
        n = round(m); now[v] = n; notes[v] += 1
        if LIFT <= bar < LOOP: n -= 2; m -= 2                 # checked in the original key
        where = f"{VOICES[v]} {NAMES[n % 12]}{n // 12 - 1} over {chord}"
        gliding = mem[sym["mGlide"] + v]
        if abs(m - n) > .12 and not gliding: errors["out of tune: " + where] += 1
        if n % 12 not in KEY | ({4} if chord == 'C' else set()) - ({3} if chord == 'C' else set()) and not gliding: errors["not in F minor: " + where] += 1
        if v == 0 and n % 12 not in (root, (root + 7) % 12): errors["bass off root and fifth: " + where] += 1
        if v == 3 and row in (0, 8) and n % 12 not in tones and not gliding: notes_off[f"{where} on the beat"] += 1
        if (v in (1, 5) and not (mono and v == 1) or steps and fixed and fixed != 12) and not (25 <= bar < 29 or 45 <= bar < 61) and n % 12 not in tones: errors["not a chord tone: " + where] += 1
    for a in now:
        for b in now:
            if a < b and abs(now[a] - now[b]) % 12 in (1, 11): clashes[f"{VOICES[a]} {NAMES[now[a]%12]} against {VOICES[b]} {NAMES[now[b]%12]} over {chord}"] += 1
    listing.setdefault((bar, row), " ".join(f"{VOICES[v]}:{NAMES[n%12]}{n//12-1}" for v, n in now.items()))
for v in ("bass", "arp") if mono else ("bass", "arp", "lead", "bass 2", "echo"):  # silence is not correct either
    if notes[VOICES.index(v)] < 8 * BARS: errors[f"{v} hardly plays"] = notes[VOICES.index(v)]
if "--list" in sys.argv:
    for k, t in listing.items(): print("bar %2d step %2d  %s" % (*k, t))
print("frames checked per voice:", {VOICES[v]: n for v, n in sorted(notes.items())}, "| slowest call", worst, "cycles")
for k, n in clashes.most_common(): print(f"semitone clash, {n} frames: {k}")
for k, n in notes_off.most_common(6): print(f"tension, {n} frames: {k}")
for k, n in errors.most_common(12): print(f"WRONG, {n} frames: {k}")
print("FAIL" if errors else "PASS")
sys.exit(bool(errors))
