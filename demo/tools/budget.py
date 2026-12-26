#!/usr/bin/env python3
"""Measure CPU use per frame: cycles from the start of the frame's work (label advance)
until the main loop is idle again (label main), over the whole opening.
usage: budget.py MODEL [FRAMES] [WAIT]"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAME = {"c64c": 19656, "drean": 20280, "ntsc": 17095, "oldntsc": 16768}
model = sys.argv[1]; n = int(sys.argv[2]) if len(sys.argv) > 2 else 700; wait = float(sys.argv[3]) if len(sys.argv) > 3 else 0.6
sym = open(f"{HERE}/build/main.sym").read()
at = {k: int(re.search(rf"label {k}=\$(\w+)", sym)[1], 16) for k in ("advance", "main", "state")}
with open(os.devnull, "w") as log:
    v = Vice(["-model", model, *sys.argv[4:], "-cart16", f"{HERE}/build/evo64-demo.bin"], log)
    time.sleep(wait)
    v.cmd("r", f"break exec {at['advance']:04x}", f"break exec {at['main']:04x}")
    def reply(pat):
        buf = b""
        while not re.search(pat, buf, re.S): buf += v.sock.recv(4096)
        return buf
    use, t0 = {}, None
    for _ in range(2 * n):
        buf = reply(rb"Stop on.*\(C:\$[0-9a-f]{4}\) $")
        clk = int(re.search(rb"(\d+)\r?\n\(C:", buf)[1])
        if re.search(rb"exec %04x\)" % at["advance"], buf):
            if t0 is None: t0 = clk
        elif t0 is not None:
            v.sock.sendall(b"m %04x %04x\n" % (at["state"], at["state"]))
            s = int(re.search(rb">C:\w+\s+(\w\w)", reply(rb">C:.*\(C:\$[0-9a-f]{4}\) $"))[1], 16)
            use.setdefault(s, []).append(clk - t0); t0 = None
        v.sock.sendall(b"x\n")
    v.close()
free = {"c64c": 63*100, "drean": 65*100, "ntsc": 65*51, "oldntsc": 64*50}[model]
print(f"{model}: about {free} cycles outside the raster kernel;", "  ".join(f"scene {s}: max {max(u)} avg {sum(u)//len(u)} (n={len(u)})" for s, u in sorted(use.items())))
