#!/usr/bin/env python3
"""Record every frame of the cartridge to an MP4 (needs ffmpeg).
usage: film.py OUT.mp4 MODEL FRAMES [extra x64sc args]"""
import os, re, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = {"c64c": "50.125", "ntsc": "59.826", "oldntsc": "60.99", "drean": "50.46"}
out, model, n, *extra = sys.argv[1:]; n = int(n)
addr = re.search(r"label kernelDone=\$(\w+)", open(f"{HERE}/build/main.sym").read())[1].zfill(4)
tmp = tempfile.mkdtemp()
with open(os.devnull, "w") as log:
    v = Vice(["-model", model, *extra, "-cart16", f"{HERE}/build/evo64-demo.bin"], log)
    time.sleep(1); v.cmd("r", f"break exec {addr}")
    t0 = time.time()
    for k in range(n):
        buf = b""
        while not re.search(rb"Stop on.*\(C:\$[0-9a-f]{4}\) $", buf, re.S): buf += v.sock.recv(4096)
        v.sock.sendall(f'screenshot "{tmp}/{k:05d}.png" 2\n'.encode()); buf = b""
        while not re.search(rb"\(C:\$[0-9a-f]{4}\) $", buf): buf += v.sock.recv(4096)
        v.sock.sendall(b"x\n")
    time.sleep(.3); v.close()
subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", FPS[model], "-i", f"{tmp}/%05d.png", "-vf",
                "scale=iw*3:-2:flags=neighbor", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p", out], check=True)
shutil.rmtree(tmp)
print(f"{out}: {n} frames, captured in {time.time()-t0:.0f}s")
