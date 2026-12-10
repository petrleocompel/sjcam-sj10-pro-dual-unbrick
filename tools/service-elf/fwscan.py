#!/usr/bin/env python3
"""fwscan.py FWUPDATE.bin - print the header, the partition table and known filesystem magics of an
SJ10 Pro SD-card update file. Read-only."""
import sys, struct

if len(sys.argv) != 2 or sys.argv[1] in ('-h', '--help'):
    sys.exit(__doc__)
p = sys.argv[1]
d = open(p, 'rb').read()
print("size", len(d), hex(len(d)))
magic, crc = struct.unpack_from('<II', d, 0x20)
print("hdr magic %08x crc %08x" % (magic, crc))
off = 0x30
parts = []
for i in range(16):
    ln, c = struct.unpack_from('<II', d, off + i*8)
    parts.append((ln, c))
print("part table:", [(hex(l), hex(c)) for l, c in parts if l])
tot = sum(l for l, c in parts)
hdr = len(d) - tot
print("sum", tot, "header size", hdr, hex(hdr))
pos = hdr
for i, (ln, c) in enumerate(parts):
    if not ln: continue
    blob = d[pos:pos+ln]
    print("part %d @%#x len %#x  head: %s" % (i, pos, ln, blob[:32].hex()))
    print("     +0x100: %s  ascii@0x100: %r" % (blob[0x100:0x120].hex(), blob[0x100:0x140]))
    pos += ln
magics = {b'hsqs': 'squashfs', b'UBI#': 'ubi-ec', b'UBI!': 'ubi-vid', b'\x1f\x8b\x08': 'gzip', b'\xfd7zXZ\x00': 'xz', b'ANDROID!': 'android', b'\x31\x18\x10\x06': 'ubifs-node', b'-rom1fs-': 'romfs', b'070701': 'cpio', b'\xd0\x0d\xfe\xed': 'dtb'}
for m, name in magics.items():
    i = 0; hits = []
    while True:
        i = d.find(m, i)
        if i < 0: break
        hits.append(i); i += 1
    print(name, len(hits), [hex(h) for h in hits[:12]])
