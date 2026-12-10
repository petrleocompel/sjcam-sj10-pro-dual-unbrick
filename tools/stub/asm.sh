#!/bin/bash
# asm.sh NAME : assemble NAME.s (arm64) into flat binary NAME.bin (single __text section, no relocations)
set -e
n="$1"
clang -c -arch arm64 "$n.s" -o "$n.o"
python3 -I - "$n.o" "$n.bin" <<'PY'
import sys,struct
d=open(sys.argv[1],'rb').read()
magic,cpu,sub,ft,ncmds,szcmds,flags,res=struct.unpack_from('<8I',d,0)
assert magic==0xfeedfacf
o=32
for _ in range(ncmds):
    cmd,sz=struct.unpack_from('<2I',d,o)
    if cmd==0x19:
        nsect=struct.unpack_from('<I',d,o+64)[0]
        for i in range(nsect):
            s=o+72+i*80
            name=d[s:s+16].rstrip(b'\0'); size,off=struct.unpack_from('<Q',d,s+40)[0],struct.unpack_from('<I',d,s+48)[0]
            nreloc=struct.unpack_from('<I',d,s+60)[0]
            if name==b'__text':
                assert nreloc==0,'relocations present: %d'%nreloc
                b=d[off:off+size]; b+=b'\0'*(-len(b)%4)
                open(sys.argv[2],'wb').write(b); print('%s: %d bytes'%(sys.argv[2],len(b)))
    o+=sz
PY
