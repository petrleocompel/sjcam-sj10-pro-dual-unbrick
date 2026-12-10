#!/usr/bin/env python3
"""patch_bld.py BLD.bin OUT.bin [--boot] [--force]

Make a RAM-only test copy of the camera bootloader (BLD) with a few entry points redirected to the stub.
The copy is only ever loaded into RAM over USB; it is never written to flash.

  * console output goes into a RAM log instead of the UART
  * waits for NAND and other interrupts are bounded
  * NAND erase and program return an error without touching the chip
  * without --boot: the jumps to ATF and to the kernel are hooked, so the stub returns to the boot ROM
  * with --boot: those two hooks are left out (stage 6, boot from RAM)

All offsets belong to one bootloader build: length 0x25338, CRC-32 a3b3b543 (SJ10 Pro Dual Screen,
firmware V0.2.5, Kioxia 256 MB NAND). Any other input is refused unless --force is given, because on a
different build the write-protection patches would land on unrelated code and protect nothing."""
import struct, sys, zlib

BLD = 0x10000000; STUB = 0x10900000
EXPECT_LEN, EXPECT_CRC = 0x25338, 0xa3b3b543

args = [a for a in sys.argv[1:] if not a.startswith('--')]
if len(args) != 2 or '-h' in sys.argv or '--help' in sys.argv:
    sys.exit(__doc__)
d = bytearray(open(args[0], 'rb').read())
crc = zlib.crc32(d) & 0xffffffff
if (len(d), crc) != (EXPECT_LEN, EXPECT_CRC):
    msg = 'input is not the expected bootloader: length %#x CRC %08x (expected %#x / %08x)' % (len(d), crc, EXPECT_LEN, EXPECT_CRC)
    if '--force' not in sys.argv:
        sys.exit(msg + '\nrefusing to patch; see --help')
    print('WARNING: ' + msg)


def b(frm, to):
    off = (to - frm) // 4
    return 0x14000000 | (off & 0x3ffffff)


def put(off, ins, expect=None):
    old = struct.unpack_from('<I', d, off)[0]
    if expect is not None: assert old == expect, 'unexpected instruction at %x: %08x' % (off, old)
    struct.pack_into('<I', d, off, ins)
    print('  %05x: %08x -> %08x' % (off, old, ins))


put(0x36f0, b(BLD+0x36f0, STUB+0x04))            # uart write -> RAM log
put(0x0830, b(BLD+0x0830, STUB+0x08))            # wait NAND irq (bounded)
put(0x0360, b(BLD+0x0360, STUB+0x0c))            # wait other irq (bounded)
put(0x0798, b(BLD+0x0798, STUB+0x10))            # status wait (bounded)
put(0x739c, 0xd503201f)                          # keep our exception vectors
put(0x850c, b(0x850c, 0x84e8))                   # ignore console keys
put(0x8544, b(BLD+0x8544, STUB+0x14))            # shell reached (boot did not happen)
put(0x8538, b(BLD+0x8538, STUB+0x18))            # key path (should not happen)
# NAND write protection for the RAM copy: erase and program return an error without touching the chip
for off in (0x1890, 0x1ba8, 0x07d8, 0x0cb8):
    put(off, 0x12800000); put(off+4, 0xd65f03c0)
if '--boot' not in sys.argv:
    put(0x9d84, b(BLD+0x9d84, STUB+0x1c))        # just before "Enter ATF" jump
    put(0x9f9c, b(BLD+0x9f9c, STUB+0x20))        # just before "Enter Kernel" jump
open(args[1], 'wb').write(d)
