#!/usr/bin/env python3
"""Record the cartridge's sound from power-on as a 48 kHz WAV, at twice real speed.
usage: record.py OUT.wav MODEL [SECONDS] [--mono] [--6581]"""
import os, struct, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
opts = [a for a in sys.argv[1:] if a.startswith("--")]
out, model, *rest = [a for a in sys.argv[1:] if not a.startswith("--")]
seconds = float(rest[0]) if rest else 54
raw = tempfile.mktemp(suffix=".wav")
args = ["-model", model, "-sidenginemodel", "256" if "--6581" in opts else "257", "-residsamp", "0",
        "-speed", "200", "-soundwarpmode", "1", "-soundrate", "96000", "-sounddev", "wav", "-soundarg", raw]
if "--mono" not in opts:
    args += ["-soundoutput", "2", "-sidextra", "1", "-sid2address", "0xD420"]
with open(os.devnull, "w") as log:
    v = Vice([*args, "-cart16", f"{HERE}/build/evo64-demo.bin"], log)
    time.sleep(seconds / 2 + 1); v.close()
data = open(raw, "rb").read(); os.remove(raw)
ch = struct.unpack("<H", data[22:24])[0]
pcm = data[44:44 + int(seconds * 48000) * ch * 2]
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", "48000", "-ac", str(ch), "-i", "-",
                "-af", "volume=5dB", out], input=pcm, check=True)
print(f"{out}: {len(pcm) / ch / 96000:.1f}s")
