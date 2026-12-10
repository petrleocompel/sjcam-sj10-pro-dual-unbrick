#!/usr/bin/env python3
"""Create the *_CHECK.ch companion of an SJ10 Pro *_FWUPDATE.bin.
The check file is the MD5 of the update file with the byte order swapped inside each 32-bit word.

Usage: make_check.py SJ10PRO_Dual_FWUPDATE.bin [output.ch]"""
import hashlib, sys

if len(sys.argv) < 2 or sys.argv[1] in ('-h', '--help'):
    sys.exit(__doc__)
src = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else src.replace('FWUPDATE.bin', 'CHECK.ch')
if out == src:
    sys.exit('give an output name: the input does not end in FWUPDATE.bin')
md5 = hashlib.md5(open(src, 'rb').read()).digest()
chk = b''.join(md5[i:i + 4][::-1] for i in range(0, 16, 4))
open(out, 'wb').write(chk)
print(out, chk.hex())
