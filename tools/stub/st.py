#!/usr/bin/env python3
"""st.py STATE.bin [LOG.bin] - decode the stub's state block (0x310 bytes dumped from 0x109f8000) and,
optionally, the console log dumped from 0x10a00000. Works on files only."""
import struct,sys
if len(sys.argv) < 2 or sys.argv[1] in ('-h','--help'): sys.exit(__doc__)
s=open(sys.argv[1],'rb').read()
q=lambda o: struct.unpack_from('<Q',s,o)[0]
w=lambda o: struct.unpack_from('<I',s,o)[0]
print('stage %d  exit code 0x%x  progress %d  log bytes %d'%(q(0),q(8),q(0x10),q(0x18)))
if q(8)==0xe0:
    print('EXCEPTION vec %d ESR %08x ELR %x FAR %x SPSR %x LR %x SP %x'%(q(0x20),q(0x28),q(0x30),q(0x38),q(0x40),q(0x48),q(0x50)))
print('hook value %x  timer ctl at entry %x'%(q(0x58),q(0x258)))
print('read-id(5): ret %d  bytes %s'%(struct.unpack_from('<i',s,0x60)[0], s[0x68:0x70].hex(' ')))
print('read-id(4): ret %d  bytes %s'%(struct.unpack_from('<i',s,0x70)[0], s[0x78:0x80].hex(' ')))
print('nand: CTR %08x CMD %08x STA %08x ID %08x INT %08x EXCTR %08x EXID %08x  FIO_CTR %08x  SCTLR %x'%(w(0x80),w(0x84),w(0x88),w(0x8c),w(0x90),w(0x94),w(0x98),w(0x9c),q(0xa0)))
print('nand config ret %d, next page %d'%(struct.unpack_from('<i',s,0xb0)[0], q(0xb8)))
if len(sys.argv)>2:
    n=q(0x18); log=open(sys.argv[2],'rb').read()[:n]
    print('---- log ----'); print(log.decode('latin1').replace('\r',''))
