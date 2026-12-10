#!/usr/bin/env python3
"""strs.py IMAGE DISASM.txt [BASE] - annotate a disassembly listing made by dis32.sh: for every
movw/movt pair print the address it builds and, if that address holds a string in IMAGE, the string.
BASE defaults to 0x20000 (the V0.2.5 sys image). Works on files only."""
import re,sys
if len(sys.argv) < 3: sys.exit(__doc__)
img=open(sys.argv[1],'rb').read(); base=int(sys.argv[3],0) if len(sys.argv)>3 else 0x20000
def s(a):
    o=a-base
    if o<0 or o>=len(img): return None
    e=img.find(b'\0',o); t=img[o:e]
    return t.decode('latin1') if 2<len(t)<200 and all(32<=c<127 or c in (10,13,9) for c in t) else None
lo={}
for l in open(sys.argv[2]):
    m=re.search(r'movw\s+(\w+), #(0x[0-9a-f]+|\d+)',l)
    if m: lo[m.group(1)]=int(m.group(2),0)
    m=re.search(r'movt\s+(\w+), #(0x[0-9a-f]+|\d+)',l)
    if m and m.group(1) in lo:
        a=(int(m.group(2),0)<<16)|lo[m.group(1)]; print(l.split(':')[0], hex(a), repr(s(a)))
