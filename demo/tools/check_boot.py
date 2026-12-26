#!/usr/bin/env python3
"""Check that the cartridge unpacks correctly: compare RAM just before the demo starts
with the assembled program. usage: check_boot.py [MODEL]"""
import os, re, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vice import Vice
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
prg = open(f"{HERE}/build/demo.prg", "rb").read()
org, prg = prg[0] | prg[1] << 8, prg[2:]
dump = f"{HERE}/build/ram.bin"
if os.path.exists(dump): os.remove(dump)
cmds = f"{HERE}/build/boot.mon"
open(cmds, "w").write(f'bank ram\nsave "{dump}" 0 {org:04x} {org + len(prg) - 1:04x}\nx\n')
open(cmds + "0", "w").write(f'break exec {org:04x}\ncommand 1 "playback \\"{cmds}\\""\nx\n')
with open(os.devnull, "w") as log:
    v = Vice(["-model", sys.argv[1] if len(sys.argv) > 1 else "c64c", "-moncommands", cmds + "0", "-cart16", f"{HERE}/build/evo64-demo.bin"], log)
    for _ in range(80):
        time.sleep(.1)
        if os.path.exists(dump) and os.path.getsize(dump) >= len(prg): break
    v.close()
ram = open(dump, "rb").read()[2:] if os.path.exists(dump) else b""
bad = [org + i for i in range(len(prg)) if i >= len(ram) or ram[i] != prg[i]]
print("FAIL" if bad else "PASS", f"{len(prg)} bytes compared, {len(bad)} wrong", " ".join("$%04x" % b for b in bad[:6]))
sys.exit(bool(bad))
