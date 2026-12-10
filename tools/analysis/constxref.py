#!/usr/bin/env python3
"""constxref.py IMAGE BASE HEXCONST... - find where a 32-bit constant is built in ARM32 code
(movw or mov #imm, followed within six instructions by movt on the same register) or stored as a
literal word. Useful for message numbers such as 0xE0010011. Scans the first 0x700000 bytes."""
import struct,sys
d=open(sys.argv[1],'rb').read(); base=int(sys.argv[2],0)
def armimm(w):
    r=(w>>8)&0xf; v=w&0xff; r*=2
    return ((v>>r)|(v<<(32-r)))&0xffffffff if r else v
for c in sys.argv[3:]:
    val=int(c,16); lo=val&0xffff; hi=val>>16; res=[]
    for off in range(0,min(len(d),0x700000)-4,4):
        w=struct.unpack_from('<I',d,off)[0]
        if w==val: res.append('lit@0x%x'%(base+off)); continue
        rd=None
        if (w&0x0ff00000)==0x03000000 and (((w>>4)&0xf000)|(w&0xfff))==lo: rd=(w>>12)&0xf
        elif (w&0x0fef0000)==0x03a00000 and armimm(w)==lo: rd=(w>>12)&0xf
        if rd is None: continue
        for k in range(1,7):
            w2=struct.unpack_from('<I',d,off+4*k)[0]
            if (w2&0x0ff00000)==0x03400000 and ((w2>>12)&0xf)==rd and (((w2>>4)&0xf000)|(w2&0xfff))==hi:
                res.append('0x%x'%(base+off)); break
    print(c, res)
