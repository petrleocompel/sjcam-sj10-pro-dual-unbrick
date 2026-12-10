#!/usr/bin/env python3
"""declog.py DIR [N] - decode the RTOS log saved from the camera's RAM by an autoexec.ash script.

Reads DIR/rtoslogN.bin (the ring buffer, 0x40000 bytes from 0x4011c4c) and DIR/prctlN.bin (0x608 bytes
from 0x18dffa0; the write position is the word at offset 0x5e0) and writes DIR/logN.flat.txt with one
message per line, prefixed by its time stamp in milliseconds. N defaults to 1.
The two addresses are for firmware V0.2.5. Works on files only."""
import struct,re,sys
if len(sys.argv) < 2 or sys.argv[1] in ('-h','--help'): sys.exit(__doc__)
d=sys.argv[1]; n=sys.argv[2] if len(sys.argv)>2 else '1'
head=struct.unpack_from('<I',open('%s/prctl%s.bin'%(d,n),'rb').read(),0x5e0)[0]
raw=open('%s/rtoslog%s.bin'%(d,n),'rb').read()
if raw[head:head+64].strip(b'\0'): raw=raw[head:]+raw[:head]   # the buffer has already wrapped
else: raw=raw[:head]
t=re.sub(r'\x1b\[[0-9;]*m','',raw.replace(b'\0',b'').decode('latin1')).replace('\r','')
out=[];ts=''
for l in t.split('\n'):
    if not l.strip(): continue
    m=re.match(r'\[(\d{8})\]\[CA53_0\]\s*(.*)',l)
    if m:
        ts=m.group(1)
        if m.group(2): out.append(ts+' '+m.group(2))
    else: out.append(ts+' '+l)
open('%s/log%s.flat.txt'%(d,n),'w').write('\n'.join(out)); print(len(out),'lines, head',hex(head))
