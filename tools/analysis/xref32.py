#!/usr/bin/env python3
"""xref32.py IMAGE BASE ADDR_OR_STRING... - find references (movw/movt pairs, literal words) to
addresses or strings in an ARM32 image such as sys.bin (BASE 0x20000). An argument that parses as
hexadecimal is taken as an address, anything else as a string to look up. Works on files only."""
import sys, struct
if len(sys.argv) < 4: sys.exit(__doc__)
img=open(sys.argv[1],'rb').read(); base=int(sys.argv[2],0)
n=len(img)//4; words=struct.unpack('<%dI'%n, img[:n*4])
targets={}
for s in sys.argv[3:]:
    try: targets[int(s,16)]=s; continue
    except ValueError: pass
    b=s.encode(); i=img.find(b)
    while i>=0: targets[base+i]=s; i=img.find(b,i+1)
print({hex(a):s for a,s in targets.items()})
for a,s in targets.items():
    i=img.find(struct.pack('<I',a))
    while i>=0:
        if i%4==0: print('lit   @%#x -> %#x %r'%(base+i,a,s))
        i=img.find(struct.pack('<I',a),i+1)
for i,w in enumerate(words):
    if (w&0x0ff00000)==0x03000000:
        rd=(w>>12)&15; lo=((w>>4)&0xf000)|(w&0xfff)
        for j in range(i+1,min(i+8,n)):
            w2=words[j]
            if (w2&0x0ff00000)==0x03400000 and ((w2>>12)&15)==rd:
                t=((((w2>>4)&0xf000)|(w2&0xfff))<<16)|lo
                if t in targets: print('movw  @%#x -> %#x %r'%(base+i*4,t,targets[t]))
                break
            if (w2&0x0ff00000)==0x03000000 and ((w2>>12)&15)==rd: break
