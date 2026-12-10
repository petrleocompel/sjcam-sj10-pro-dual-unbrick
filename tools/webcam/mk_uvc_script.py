#!/usr/bin/env python3
"""mk_uvc_script.py SYS.bin OUT.ash [--diag] [--force]

Generate the autoexec.ash that turns the SJ10 Pro Dual Screen (firmware V0.2.5) into a USB webcam.

SYS.bin is the body of the `sys` image of the V0.2.5 update file (tools/service-elf/fwsplit.py writes
it). The script takes the high-speed UVC descriptor table out of it, drops the MJPEG format and its
frames (the firmware advertises MJPEG but cannot send it), renumbers H.264 to format index 1, makes
1920x1080 the default frame, fixes the length fields and emits the result as `writel` commands that
overwrite the table in the camera's RAM at boot. Nothing is written to flash.

--diag   also save the RTOS log and the patched descriptor to the SD card 45 s after the UVC start
--force  skip the check that SYS.bin is the V0.2.5 image (length 0x15c5780, CRC-32 021c6c32);
         the addresses below are wrong for any other firmware

This script only reads SYS.bin and writes OUT.ash."""
import struct, sys, zlib

BASE = 0x20000                                   # load address of the sys image
HS, HSLEN, LENFIELD = 0x158b968, 0x25c, 0x158be88  # high-speed descriptor table, its length, where the length is stored
EXPECT_LEN, EXPECT_CRC = 0x15c5780, 0x021c6c32

args = [a for a in sys.argv[1:] if not a.startswith('--')]
if len(args) != 2 or '-h' in sys.argv or '--help' in sys.argv:
    sys.exit(__doc__)
img = open(args[0], 'rb').read()
crc = zlib.crc32(img) & 0xffffffff
if (len(img), crc) != (EXPECT_LEN, EXPECT_CRC):
    msg = 'SYS.bin is not the V0.2.5 sys image: length %#x CRC %08x (expected %#x / %08x)' % (len(img), crc, EXPECT_LEN, EXPECT_CRC)
    if '--force' not in sys.argv:
        sys.exit(msg + '\nrefusing to continue; see --help')
    print('WARNING: ' + msg, file=sys.stderr)
blob = img[HS-BASE:HS-BASE+HSLEN]
# split into descriptors
ds = []; i = 0
while i < len(blob): l = blob[i]; ds.append(bytearray(blob[i:i+l])); i += l
assert i == HSLEN
out = []; fmt = None; in_vs = False
for d in ds:
    if d[1] == 0x04 and d[5] == 0x0e and d[6] == 0x02: in_vs = True          # VideoStreaming interface
    if in_vs and d[1] == 0x24 and d[2] in (0x06, 0x07): continue             # drop the MJPEG format and its frames
    if d[1] == 0x24 and d[2] == 0x01 and len(d) == 0x0f and d[3] == 2:       # VS input header
        d = bytearray(d[:14]); d[0] = 0x0e; d[3] = 1
    if d[1] == 0x24 and d[2] == 0x10:                                        # H.264 (frame-based) format
        d[3] = 1; d[22] = 3; fmt = d                                         # bFormatIndex=1, bDefaultFrameIndex=3 (1080p)
    out.append(d)
assert fmt is not None and fmt[22] == 3 and fmt[23] == 0
# length fields
def idx(pred): return next(k for k, d in enumerate(out) if pred(d))
cfg = idx(lambda d: d[1] == 0x02); vc = idx(lambda d: d[1] == 0x24 and d[2] == 0x01 and len(d) == 0x0d)
vs = idx(lambda d: d[1] == 0x24 and d[2] == 0x01 and len(d) == 0x0e)
ep_vs = len(out) - 1; assert out[ep_vs][1] == 0x05
vc_end = idx(lambda d: d[1] == 0x05)                                         # the first endpoint (interrupt) ends the VC part
struct.pack_into('<H', out[vc], 5, sum(len(d) for d in out[vc:vc_end]))
struct.pack_into('<H', out[vs], 4, sum(len(d) for d in out[vs:ep_vs]))
struct.pack_into('<H', out[cfg], 2, sum(len(d) for d in out[cfg:]))
new = b''.join(out); pad = (-len(new)) % 4
print('new HS length', hex(len(new)), 'VC', out[vc][5:7].hex(), 'VS', out[vs][4:6].hex(), 'cfg', out[cfg][2:4].hex(), file=sys.stderr)
data = new + blob[len(new):len(new)+pad]
L = ['t app test uvc 1']
start = (HS + sum(len(d) for d in out[:cfg])) & ~3
for a in range(start, HS + len(data), 4):
    L.append('writel 0x%x 0x%08x' % (a, struct.unpack_from('<I', data, a - HS)[0]))
L.append('writel 0x%x 0x%x' % (LENFIELD, len(new)))
L += ['sleep 15000', 'writel 0x69f3fc 0x7', 't app msg 0xF0010399 0 0']
if '--diag' in sys.argv:
    L += ['sleep 45000', 'savebin c:\\prctl1.bin 0x18dffa0 l 0x608', 'savebin c:\\rtoslog1.bin 0x4011c4c l 0x40000', 'savebin c:\\desc1.bin 0x158b960 l 0x540']
open(args[1], 'w').write('\n'.join(L) + '\n'); print(len(L), 'lines', file=sys.stderr)
