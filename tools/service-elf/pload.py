#!/usr/bin/env python3
"""pload.py - show, extract and compare the system load map ("PloadInfo", 30 words = 0x78 bytes).

  pload.py show SRC [--dsp-buf-size N]
  pload.py extract SRC OUT.bin [--dsp-buf-size N]
  pload.py diff SRC_A SRC_B

SRC is recognised by its content:
  * a raw 0x78-byte file (what `extract` writes and build_elf.py --pload reads)
  * a text file with 30 hexadecimal words (comments after # are ignored)
  * a user partition table: a 2048-byte userptb.bin, or mtd0.bin ("VENDOR_DATA") from a Linux-side backup
  * a NAND boot-area dump made by tools/stub/run_cam.sh (data.bin; the table is at 0x20000)
  * an SD-card update file (*_FWUPDATE.bin; the map is in its header at 0x1b8)

In the update file one word (DspBufSize, word 27) differs from what a working camera has in flash.
Give --dsp-buf-size to override it (0x12a38 was read from a working V0.2.5 camera).
Read-only apart from the OUT.bin it is asked to write."""
import struct, sys

MAGIC = 0x8732DFE6
N = 30
NAMES = {
    0: 'load base (our reading)',
    1: 'end of read-only part', 2: 'end of read-only part', 3: 'end of read-only part',
    4: 'end of read-only part', 5: 'end of read-only part',
    6: 'start of read-write part',
    7: 'end of system', 8: 'end of system', 9: 'end of system', 10: 'end of system', 11: 'end of system',
    12: 'length of read-only part',
    18: 'length of read-write part',
    24: 'LinkerStubStart',
    26: 'DspBufStart',
    27: 'DspBufSize',
}


def load(path, dsp=None):
    d = open(path, 'rb').read()
    kind = None
    if len(d) == 4 * N:
        kind, raw = 'raw', d
    else:
        try:
            t = d.decode('ascii')
            words = [int(x, 16) for line in t.splitlines() for x in line.split('#')[0].replace(',', ' ').split()]
            if len(words) == N:
                kind, raw = 'text', struct.pack('<%dI' % N, *words)
        except (UnicodeDecodeError, ValueError):
            pass
    if kind is None:
        def m(o):
            return len(d) >= o + 4 and struct.unpack_from('<I', d, o)[0] == MAGIC
        if m(0x04) and len(d) >= 0x454 + 4 * N:
            kind, raw = 'user partition table', d[0x454:0x454 + 4 * N]
        elif m(0x20004) and len(d) >= 0x20454 + 4 * N:
            kind, raw = 'NAND boot-area dump', d[0x20454:0x20454 + 4 * N]
        elif m(0x20) and len(d) >= 0x230:
            kind, raw = 'update file header', d[0x1b8:0x1b8 + 4 * N]
        else:
            sys.exit('%s: not recognised (see --help for the accepted inputs)' % path)
    w = list(struct.unpack('<%dI' % N, raw))
    if dsp is not None:
        w[27] = dsp
    return kind, w


def show(path, kind, w):
    print('%s (%s)' % (path, kind))
    for i, v in enumerate(w):
        print('  %2d +0x%02x  %08x  %s' % (i, 4 * i, v, NAMES.get(i, '')))
    print('  end of system - load base = %#x  (compare with the length of the sys image body)' % (w[7] - w[0]))


def main():
    a = sys.argv[1:]
    dsp = None
    if '--dsp-buf-size' in a:
        i = a.index('--dsp-buf-size')
        dsp = int(a[i + 1], 0)
        del a[i:i + 2]
    if not a or a[0] in ('-h', '--help'):
        sys.exit(__doc__)
    if a[0] == 'show' and len(a) == 2:
        show(a[1], *load(a[1], dsp))
    elif a[0] == 'extract' and len(a) == 3:
        kind, w = load(a[1], dsp)
        show(a[1], kind, w)
        open(a[2], 'wb').write(struct.pack('<%dI' % N, *w))
        print('wrote', a[2])
    elif a[0] == 'diff' and len(a) == 3:
        ka, wa = load(a[1])
        kb, wb = load(a[2])
        print('A = %s (%s)\nB = %s (%s)' % (a[1], ka, a[2], kb))
        n = 0
        for i, (x, y) in enumerate(zip(wa, wb)):
            if x != y:
                n += 1
                print('  %2d +0x%02x  A %08x  B %08x  %s' % (i, 4 * i, x, y, NAMES.get(i, '')))
        print('identical' if n == 0 else '%d of %d words differ' % (n, N))
        sys.exit(1 if n else 0)
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main()
