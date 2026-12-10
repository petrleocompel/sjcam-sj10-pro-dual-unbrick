#!/usr/bin/env python3
"""bootarea_split.py DATA.bin OUTDIR - cut the boot images out of a NAND boot-area dump.

DATA.bin is the file tools/stub/run_cam.sh downloads (the first 0x280000 bytes of the flash, i.e.
blocks 0..19). The system partition table in block 0 (offset 0x1000) says where each image starts,
how long it is and what its CRC-32 is. For every entry with a length the script cuts the body out,
checks the CRC and writes:

  bst.bin  bld.bin  pba.bin  atf.bin     (BOOTSTRAP, BOOTLOADER, FW_UPDATER, ARM_TRUST_FW)
  sysptb.bin  userptb.bin                (2048 bytes each)
  pload.bin                              (0x78 bytes from the user partition table at 0x454)

An image whose CRC does not match is reported and not written. The entry layout used here was read
off one V0.2.5 camera; the CRC check is what tells you whether it also fits yours.
Read-only with respect to the input."""
import os, struct, sys, zlib

BLOCK = 0x20000
SHORT = {'BOOTSTRAP': 'bst', 'BOOTLOADER': 'bld', 'FW_UPDATER': 'pba', 'ARM_TRUST_FW': 'atf'}


def main():
    if len(sys.argv) != 3 or sys.argv[1] in ('-h', '--help'):
        sys.exit(__doc__)
    d = open(sys.argv[1], 'rb').read()
    out = sys.argv[2]
    if len(d) < 2 * BLOCK:
        sys.exit('dump is too short: need at least blocks 0 and 1')
    os.makedirs(out, exist_ok=True)
    bad = 0
    for i in range(8):
        e = 0x1010 + i * 0x40
        name = d[e:e + 16].split(b'\0')[0]
        if not name or not all(48 <= c < 127 for c in name):
            break
        name = name.decode()
        _, span, nblk, start, mem, ln, _, crc = struct.unpack_from('<8I', d, e + 0x20)
        if ln in (0, 0xFFFFFFFF):
            print('%-13s block %d: no image length recorded, skipped' % (name, start))
            continue
        off = start * BLOCK
        body = d[off:off + ln]
        ok = len(body) == ln and zlib.crc32(body) & 0xFFFFFFFF == crc
        print('%-13s block %d (+%d) len=%#x mem=%#x crc=%08x %s' %
              (name, start, nblk, ln, mem, crc, 'OK' if ok else 'CRC MISMATCH or outside the dump'))
        if not ok:
            bad += 1
            continue
        fn = SHORT.get(name, name.lower()) + '.bin'
        open(os.path.join(out, fn), 'wb').write(body)
    open(os.path.join(out, 'sysptb.bin'), 'wb').write(d[0x1000:0x1800])
    up = d[BLOCK:BLOCK + 0x800]
    open(os.path.join(out, 'userptb.bin'), 'wb').write(up)
    if struct.unpack_from('<I', up, 4)[0] == 0x8732DFE6:
        open(os.path.join(out, 'pload.bin'), 'wb').write(up[0x454:0x454 + 0x78])
        print('user partition table: magic OK, BldMagicCode=%08x, pload.bin written' % struct.unpack_from('<I', up, 8)[0])
    else:
        bad += 1
        print('user partition table: magic not found at 0x20004, pload.bin not written')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
