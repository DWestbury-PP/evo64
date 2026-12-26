#!/usr/bin/env python3
"""Walk through every menu page in VICE, with a screenshot of each, by feeding key codes to readKey.
usage: menu_tour.py MODEL OUTDIR [extra x64sc args]"""
import sys,re,time,os; os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0,"tools")
from vice import Vice
sym=open("build/main.sym").read(); a=lambda n:int(re.search(rf"label {n}=\$(\w+)",sym)[1],16)
m,out,*extra=sys.argv[1:]; os.makedirs(out,exist_ok=True)
v=Vice(["-model",m,"-warp",*extra,"-cart16","build/evo64-demo.bin"],open(out+"/log","w"))
P=rb"\(C:\$[0-9a-f]{4}\) $"
def reply(p):
    b=b""
    while not re.search(p,b,re.S):
        g=v.sock.recv(4096)
        if not g: raise OSError("VICE closed")
        b+=g
    return b
def do(c): v.sock.sendall(c.encode()+b"\n"); return reply(P)
def cont(n=1):
    if n>1: do(f"ignore 1 {n-1:x}")
    v.sock.sendall(b"x\n"); reply(rb"Stop on.*"+P)
def peek(n): return int(re.search(rb">C:\w+\s+(\w\w)",do("m %04x %04x"%(a(n),a(n))))[1],16)
time.sleep(1); v.cmd("r","break exec %04x"%a("advance")); v.sock.settimeout(20); reply(rb"Stop on.*"+P)
cont(300)
# skip to the menu the way anyKey does it
do("> %04x 00"%a("lastKey")); do("del 1"); do("break exec %04x"%a("anyKey")); v.sock.sendall(b"x\n"); reply(rb"Stop on.*"+P)
bytes_=open("build/demo.prg","rb").read(); org=bytes_[0]|bytes_[1]<<8; off=a("anyKey")-org+2; code=bytes_[off:off+60]
skip=a("anyKey")+code.index(bytes([0xa9,9,0x85]))
do("r pc = %04x"%skip); do("del 2"); do("break exec %04x"%a("readKey")); v.sock.sendall(b"x\n"); reply(rb"Stop on.*"+P)
def key(k):
    do("> 0400 a9 %02x 60"%k) if k else do("> 0400 a9 00 60"); do("r pc = 0400"); n[0]+=1
    v.sock.sendall(b"x\n"); reply(rb"Stop on.*"+P)
n=[0]; 
def shot(name):
    for _ in range(3): key(0)
    do(f'screenshot "{os.path.abspath(out)}/{name}.png" 2')
shot("0menu"); st=[]
for k in range(1,6):
    key(k); st.append(peek("menuPage")); shot(f"{k}page")
    if k==2:
        for q in (1,2,3): key(q); st.append(("solo",peek("solo")))
        key(1)
    if k==3: key(10); shot("6flat"); key(1); shot("7flat"); 
    key(9); st.append((peek("menuPage"),peek("solo"),peek("flat")))
key(7); key(7); st.append(("item",peek("menuItem"))); key(6); st.append(("item",peek("menuItem"))); shot("8moved")
key(8); st.append(("opened",peek("menuPage"))); key(9)
print(m,st)
do("del 3"); do("break exec %04x"%a("start"))
do("> 0400 a9 09 60"); do("r pc = 0400"); v.sock.sendall(b"x\n"); reply(rb"Stop on.*"+P); print(m,"SPACE in the menu restarted the show")
v.close()
