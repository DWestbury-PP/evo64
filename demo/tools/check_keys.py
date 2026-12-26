#!/usr/bin/env python3
"""Check the keyboard and joystick code in a 6502 emulator with a simulated CIA (needs pip install py65)."""
import os, re; os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from py65.devices.mpu6502 import MPU
from py65.memory import ObservableMemory
sym={m[0]:int(m[1],16) for m in re.findall(r"label (\w+)=\$(\w+)",open("build/main.sym").read())}
prg=open("build/demo.prg","rb").read(); m=ObservableMemory(); org=prg[0]|prg[1]<<8
for i,b in enumerate(prg[2:]): m._subject[org+i]=b
keys=set(); joy=0xff; port=[0xff]
m.subscribe_to_write([0xdc00],lambda a,v: port.__setitem__(0,v) or v)
m.subscribe_to_read([0xdc01],lambda a: 0xff&~sum(1<<c for r,c in keys if not port[0]>>r&1))
m.subscribe_to_read([0xdc00],lambda a: port[0]&joy)
c=MPU(memory=m)
def call(n):
    c.pc,c.sp=sym[n],0xfd; m._subject[0x1fe]=0xfe; m._subject[0x1ff]=0xff
    while c.pc!=0xffff: c.step()
    return c.a
K={"1":(7,0),"2":(7,3),"3":(1,0),"4":(1,3),"5":(2,0),"DOWN":(0,7),"RETURN":(0,1),"SPACE":(7,4),"T":(2,6)}
want={"1":1,"2":2,"3":3,"4":4,"5":5,"DOWN":7,"RETURN":8,"SPACE":9,"T":10}; ok=True
def t(name,ks,j,exp):
    global joy,ok
    keys.clear(); joy=0xff; call("readKey"); keys.update(ks); joy=j; a=call("readKey"); b=call("readKey")
    good=(a,b)==(exp,0); ok&=good; print(name,a,"then",b,"" if good else "WRONG, want %d"%exp)
for k,v in K.items(): t(k,[v],0xff,want[k])
t("SHIFT+DOWN",[(0,7),(1,7)],0xff,6); t("RSHIFT+DOWN",[(0,7),(6,4)],0xff,6)
t("joy up",[],0xfe,6); t("joy down",[],0xfd,7); t("joy fire",[],0xef,8)
def anyk(ks,j):
    global joy
    keys.clear(); keys.update(ks); joy=j; m._subject[sym["state"]]=6; call("anyKey"); return m._subject[sym["state"]]
r=[anyk([],0xff),anyk([(3,3)],0xff),anyk([],0xef)]; good=r==[6,sym.get("MENU",17),17]; ok&=good; print("skip: none/key/fire -> scene",r); print("PASS" if ok else "FAIL")
