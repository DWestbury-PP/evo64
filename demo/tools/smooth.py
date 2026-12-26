#!/usr/bin/env python3
"""Count the frames each update takes, per scene: 1 is smooth, 2 is a dropped frame. Runs on through the menu and
the automatic restart, so it also finds crashes in a long run.
usage: smooth.py MODEL SECONDS"""
import os,sys,re,time,collections; os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0,"tools")
from vice import Vice
sym=open("build/main.sym").read(); a=lambda n:int(re.search(rf"label {n}=\$(\w+)",sym)[1],16)
m=sys.argv[1]; F={"c64c":19656,"ntsc":17095,"oldntsc":16768,"drean":20280}[m]
lg=f"build/smooth_{m}.log"; v=Vice(["-model",m,"-warp","-sidextra","1","-sid2address","0xD420","-sidenginemodel","257","-cart16","build/evo64-demo.bin"],open(lg,"w"))
d=collections.defaultdict(collections.Counter); last=None; s=-1; end="time limit"; t0=time.time(); first=clk=0
def reply(p):
    b=b""
    while not re.search(p,b,re.S):
        g=v.sock.recv(4096)
        if not g: raise OSError("closed")
        b+=g
    return b
try:
    time.sleep(1); v.cmd("r","break exec %04x"%a("advance")); v.sock.settimeout(10)
    while time.time()-t0<float(sys.argv[2]):
        clk=int(re.search(rb"(\d+)\r?\n\(C:",reply(rb"Stop on.*\(C:\$[0-9a-f]{4}\) $"))[1])
        v.sock.sendall(b"m %04x %04x\n"%(a("state"),a("state")))
        s=int(re.search(rb">C:\w+\s+(\w\w)",reply(rb">C:.*\(C:\$[0-9a-f]{4}\) $"))[1],16)
        if last: d[s][round((clk-last)/F)]+=1
        else: first=clk
        last=clk; v.sock.sendall(b"x\n")
except OSError as e:
    end=f"{type(e).__name__} {e}; VICE exit code {v.p.poll()}; log: "+" | ".join(open(lg,errors="replace").read().strip().splitlines()[-2:])[-300:]
v.close()
print(m,"scene {frames per update: count}"," ".join(f"{k}:{dict(sorted(c.items()))}" for k,c in sorted(d.items())),f"| emulated {(last or 0)/1e6:.0f}M cycles, last scene {s}, ended by {end}",sep="\n  ")
