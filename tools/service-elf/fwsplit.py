#!/usr/bin/env python3
"""fwsplit.py FWUPDATE.bin OUTDIR - split an SJ10 Pro SD-card update file into its five images.

Writes NAME.hdr (256-byte image header) and NAME.bin (image body) for sys, dsp, rom, lnx and rfs,
checking the CRC-32 of every body against its header. sys.bin is the input of the analysis and
webcam scripts (ARM32 code, load address 0x20000). Read-only with respect to the input."""
import os, struct, sys, zlib

MAGIC = 0xA324EB90
NAMES = ['sys', 'dsp', 'rom', 'lnx', 'rfs']


def main():
    if len(sys.argv) != 3 or sys.argv[1] in ('-h', '--help'):
        sys.exit(__doc__)
    d = open(sys.argv[1], 'rb').read()
    if struct.unpack_from('<I', d, 0x20)[0] != 0x8732DFE6:
        sys.exit('not an SD-card update .bin (magic at 0x20 is wrong)')
    os.makedirs(sys.argv[2], exist_ok=True)
    tbl = struct.unpack_from('<10I', d, 0x30)
    off = 0x230
    for name, ln in zip(NAMES, tbl[0::2]):
        hdr = d[off:off + 256]
        crc, ver, date, blen, mem, flag, magic = struct.unpack('<7I', hdr[:28])
        if magic != MAGIC:
            sys.exit('%s: bad image magic %08x' % (name, magic))
        body = d[off + 256:off + 256 + blen]
        ok = len(body) == blen and zlib.crc32(body) & 0xFFFFFFFF == crc
        print('%s: len=%#x crc=%08x %s date=%d-%02d-%02d mem=%#x' %
              (name, blen, crc, 'OK' if ok else 'CRC ERROR', date >> 16, (date >> 8) & 255, date & 255, mem))
        if not ok:
            sys.exit(1)
        open(os.path.join(sys.argv[2], name + '.hdr'), 'wb').write(hdr)
        open(os.path.join(sys.argv[2], name + '.bin'), 'wb').write(body)
        off += ln


if __name__ == '__main__':
    main()
