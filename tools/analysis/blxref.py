#!/usr/bin/env python3
"""blxref.py IMAGE BASE HEXADDR... - find ARM32 BL/B instructions (conditional ones too) that
branch to one of the given addresses. Answers "who calls this function" in the sys image."""
import struct,sys
d=open(sys.argv[1],'rb').read(); base=int(sys.argv[2],0); T={int(a,16) for a in sys.argv[3:]}
for off in range(0,len(d)-3,4):
    w=struct.unpack_from('<I',d,off)[0]
    if (w>>25)&7==5 and (w>>28)!=0xf:
        imm=w&0xffffff
        if imm&0x800000: imm-=1<<24
        t=(base+off+8+imm*4)&0xffffffff
        if t in T: print('%s @0x%x -> 0x%x'%('bl' if w&(1<<24) else 'b ',base+off,t))
