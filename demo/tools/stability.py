#!/usr/bin/env python3
"""Check that the raster kernel starts on the same line and cycle every frame,
and that no frame is dropped. usage: stability.py MODEL [ADDRESS] [FRAMES]"""
import collections, os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAME = {"c64c": 19656, "c64": 19656, "drean": 20280, "ntsc": 17095, "oldntsc": 16768}
model = sys.argv[1]; addr = (sys.argv[2] if len(sys.argv) > 2 else "4000").zfill(4); n = int(sys.argv[3]) if len(sys.argv) > 3 else 150
wait = float(os.environ.get("WAIT", 2 if addr == "4000" else 13))
with open(os.devnull, "w") as log:
    v = Vice(["-model", model, "-sidextra", "1", "-sid2address", "0xD420", "-cart16", os.environ.get("CART") or f"{HERE}/build/evo64-demo.bin"], log)
    time.sleep(wait)
    v.cmd("r", f"break exec {addr}")
    pos, clocks = collections.Counter(), []
    for _ in range(n):
        buf = b""
        while not re.search(rb"#1 \(Stop on.*\(C:\$[0-9a-f]{4}\) $", buf, re.S):
            buf += v.sock.recv(4096)
        m = re.search(rb"exec %s\)\s+(\d+)/\$\w+,\s+(\d+)/" % addr.encode(), buf)
        pos[(int(m[1]), int(m[2]))] += 1
        clocks.append(int(re.search(rb"(\d+)\r?\n\(C:", buf)[1]))
        v.sock.sendall(b"x\n")
    v.close()
gaps = collections.Counter(b - a for a, b in zip(clocks, clocks[1:]))
ok = len(pos) == 1 and set(gaps) == {FRAME[model]}
print(f"{'PASS' if ok else 'FAIL'} {model:8} {os.path.basename(os.environ.get("CART", ""))} kernel ${addr}: line/cycle {dict(pos)}, frame lengths {dict(gaps)}")
sys.exit(not ok)
