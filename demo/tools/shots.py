#!/usr/bin/env python3
"""Screenshot the cartridge at given emulated seconds.
usage: shots.py OUTDIR MODEL SEC[,SEC...] [extra x64sc args]"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLOCK = {"c64": 985248, "c64c": 985248, "drean": 1023440, "ntsc": 1022727, "oldntsc": 1022727}


def main():
    out, model, secs, *extra = sys.argv[1:]
    out = os.path.abspath(out); os.makedirs(out, exist_ok=True)
    secs = [float(s) for s in secs.split(",")]
    cart = os.environ.get("CART") or f"{HERE}/build/evo64-demo.bin"
    with open(f"{out}/{model}.log", "w") as log:
        v = Vice(["-model", model, *extra, "-cart16", cart], log)
        time.sleep(1.5)
        i, deadline, now = 0, time.time() + secs[-1] + 15, 0
        while i < len(secs) and time.time() < deadline and v.p.poll() is None:
            f = f"{out}/{model}-{i:03d}.png"
            m = re.findall(r"^\.;.*?(\d+)\s*$", v.cmd("r"), re.M)
            now = int(m[-1]) / CLOCK[model]
            if now >= secs[i]:
                r = v.cmd(f'screenshot "{f}" 2', "r")
                i += 1
            else:
                time.sleep(min(0.25, max(0.004, (secs[i] - now) * 0.8)))
        time.sleep(0.2)
        v.close()
    print(f"{model}: {i}/{len(secs)} shots, last at {now:.2f}s")


if __name__ == "__main__":
    main()
