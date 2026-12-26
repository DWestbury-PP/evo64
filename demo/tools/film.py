#!/usr/bin/env python3
"""Record every frame of the cartridge to an MP4 (needs ffmpeg).
usage: film.py OUT.mp4 MODEL FRAMES [extra x64sc args]
Set SKIP to leave out the first frames, EVERY=N to keep only each Nth, and AUDIO to a 48 kHz recording that starts at power-on to add sound in sync."""
import os, re, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = {"c64c": "50.125", "ntsc": "59.826", "oldntsc": "60.99", "drean": "50.46"}
CLOCK = {"c64c": 985248, "ntsc": 1022730, "oldntsc": 1022730, "drean": 1023440}
EVERY = int(os.environ.get('EVERY', 1))
out, model, n, *extra = sys.argv[1:]; n = int(n)
addr = re.search(r"label advance=\$(\w+)", open(f"{HERE}/build/main.sym").read())[1].zfill(4)
tmp = tempfile.mkdtemp()
with open(os.devnull, "w") as log:
    v = Vice(["-model", model, *extra, "-cart16", f"{HERE}/build/evo64-demo.bin"], log)
    time.sleep(1); v.cmd("r", f"break exec {addr}", *([f"ignore 1 {hex(int(os.environ['SKIP']))[2:]}"] if "SKIP" in os.environ else []))
    t0 = time.time()
    v.sock.settimeout(4 + int(os.environ.get('SKIP', 0)) / 25 + EVERY / 10)
    for k in range(n):
        buf = b""
        while not re.search(rb"Stop on.*\(C:\$[0-9a-f]{4}\) $", buf, re.S): buf += v.sock.recv(4096)
        if k == 0: start = int(re.search(rb"(\d+)\r?\n\(C:", buf)[1]) / CLOCK[model]
        v.sock.sendall(f'screenshot "{tmp}/{k:05d}.png" 2\n'.encode()); buf = b""
        while not re.search(rb"\(C:\$[0-9a-f]{4}\) $", buf): buf += v.sock.recv(4096)
        if EVERY > 1:
            v.sock.sendall(f"ignore 1 {EVERY - 1:x}\n".encode()); buf = b""
            while not re.search(rb"\(C:\$[0-9a-f]{4}\) $", buf): buf += v.sock.recv(4096)
        v.sock.sendall(b"x\n")
    time.sleep(.3); v.close()
subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", FPS[model], "-i", f"{tmp}/%05d.png",
                *(["-ss", f"{start:.3f}", "-i", os.environ["AUDIO"], "-c:a", "aac", "-b:a", "256k", "-shortest"] if "AUDIO" in os.environ else []), "-vf",
                "scale=iw*3:-2:flags=neighbor", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p", out], check=True)
shutil.rmtree(tmp)
print(f"{out}: {n} frames from {start:.3f}s, captured in {time.time()-t0:.0f}s")
