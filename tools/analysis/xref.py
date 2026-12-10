#!/usr/bin/env python3
"""xref.py IMAGE BASE STRING... - find references (ADRP+ADD, ADR, literal pointers) to strings
in an AArch64 image such as the bootloader (BASE 0x10000000). Works on files only."""
import sys, struct
if len(sys.argv) < 4: sys.exit(__doc__)
img=open(sys.argv[1],'rb').read(); base=int(sys.argv[2],0)
n=len(img)//4; words=struct.unpack('<%dI'%n, img[:n*4])
def find_str(s):
    out=[]; b=s.encode(); i=img.find(b)
    while i>=0:
        out.append(base+i); i=img.find(b,i+1)
    return out
targets={}
for s in sys.argv[3:]:
    for a in find_str(s): targets[a]=s
print({hex(a):s for a,s in targets.items()})
tset=set(targets)
# literal 64-bit pointers
for a in tset:
    for pat in (struct.pack('<Q',a), ):
        i=img.find(pat)
        while i>=0:
            print('ptr   @%#x -> %#x %r'%(base+i,a,targets[a])); i=img.find(pat,i+1)
for i,w in enumerate(words):
    pc=base+i*4
    if (w&0x9f000000)==0x90000000:  # adrp
        rd=w&31; imm=((w>>5)&0x7ffff)<<2 | ((w>>29)&3)
        if imm&(1<<20): imm-=1<<21
        page=(pc&~0xfff)+(imm<<12)
        for j in range(i+1,min(i+6,n)):
            w2=words[j]
            if (w2&0xffc00000)==0x91000000 and ((w2>>5)&31)==rd:
                t=page+((w2>>10)&0xfff)
                if t in tset: print('adrp  @%#x -> %#x %r'%(pc,t,targets[t]))
                break
    elif (w&0x9f000000)==0x10000000:  # adr
        imm=((w>>5)&0x7ffff)<<2 | ((w>>29)&3)
        if imm&(1<<20): imm-=1<<21
        t=pc+imm
        if t in tset: print('adr   @%#x -> %#x %r'%(pc,t,targets[t]))
