#!/usr/bin/env python3
"""Build a service .elf for AmbaUSB from an existing service .elf and parts of another firmware.

Usage:
  build_elf.py BASE.elf OUT.elf [--bin FWUPDATE.bin] [--bld bld_body.bin] [--bst bst.bin] [--pba pba.bin]
               [--pload OLD.bin NEW.bin] [--nand kioxia]
  build_elf.py BASE.elf --verify-only

--bin    take sys/dsp/rom/lnx/rfs from an SD-card update file (*_FWUPDATE.bin), including their headers
--bld    replace the bootloader (BLD) with the given body (the 256-byte header is recalculated)
--bst    replace the bootstrap (BST, exactly 4096 bytes)
--pba    replace the firmware updater (PBA)
--pload  rewrite the system load map (PloadInfo) that is compiled into the ELF's built-in programmer:
         OLD.bin = the 0x78 bytes the programmer currently writes, NEW.bin = the 0x78 bytes that match
         the `sys` image being flashed. See docs/unbricking.md for why this matters.
--nand   rewrite the NAND chip parameters in the programmer, BLD and PBA (toshiba -> kioxia)

The offsets below belong to one specific base file: SJ10Pro_V0.1.0N_20220423.elf
(51,935,875 bytes, SHA-256 484a025b8e82bf9d...). Other service ELFs will fail the built-in checks.
Nothing here talks to a camera; the script only reads and writes files.
"""
import struct, sys, zlib, argparse

CODE_OFF = 0x10000          # .text in the file
CODE_BASE = 0x08000000
FW_OFF = 0x3285A            # .fwdata in the file
FW_BASE = 0x0802285A
FW_SIZE = 0x03003FA6
TABLE = 0x0801FE18          # begin[11], end[11]
MAGIC = 0xA324EB90
# index in the table -> name; ORDER is the physical order in the file
IDX = {0: 'bst', 1: 'bld', 2: 'pba', 3: 'atf', 5: 'sys', 6: 'rom', 7: 'dsp', 8: 'lnx', 9: 'dtb', 10: 'rfs'}
ORDER = ['bst', 'bld', 'pba', 'atf', 'sys', 'dsp', 'rom', 'lnx', 'dtb', 'rfs']

NAND = {
    'toshiba': (0x08000005, 0x04004040, 0x04000002, 0x05020202, 0x00000001, 0x0514050C,
                0x0C050C0C, 0x0A0A0A05, 0x16640C14, 0x3C000A3C, 0x00640F64),
    'kioxia': (0x08000005, 0x04004080, 0x04000002, 0x05050202, 0x00000001, 0x050F050A,
               0x07050A0A, 0x0A0A0705, 0x10640A14, 0x3C000764, 0x00644664),
}


def rup(x, a):
    return (x + a - 1) // a * a


def read_table(elf):
    o = CODE_OFF + (TABLE - CODE_BASE)
    v = struct.unpack('<22I', elf[o:o + 88])
    return list(v[:11]), list(v[11:])


def parse(elf):
    """Return {name: (header256, body, crc_ok)} and check the layout."""
    begin, end = read_table(elf)
    out = {}
    for i, name in IDX.items():
        s = begin[i] - FW_BASE + FW_OFF
        hdr = elf[s:s + 256]
        crc, ver, date, ln, mem, flag, magic = struct.unpack('<7I', hdr[:28])
        assert magic == MAGIC, (name, hex(magic))
        body = elf[s + 256:s + 256 + ln]
        assert len(body) == ln, name
        calc = zlib.crc32(body) & 0xFFFFFFFF
        size = end[i] - begin[i]
        assert size == 0x100 + rup(0x100 + ln, 0x800), (name, hex(size), hex(ln))
        out[name] = (hdr, body, calc == crc)
    return out


def mkhdr(old_hdr, body, flag_from_len=False):
    crc, ver, date, ln, mem, flag, magic = struct.unpack('<7I', old_hdr[:28])
    ln = len(body)
    if flag_from_len:
        flag = (ln << 5) & 0xFFFFFFFF
    return struct.pack('<7I', zlib.crc32(body) & 0xFFFFFFFF, ver, date, ln, mem, flag, magic) + old_hdr[28:]


def patch_nand(blob, src, dst, what):
    a = struct.pack('<11I', *NAND[src])
    b = struct.pack('<11I', *NAND[dst])
    n = blob.count(a)
    if n != 1:
        raise SystemExit(f'{what}: NAND parameters "{src}" found {n} times, expected exactly 1')
    print(f'  {what}: NAND parameters {src} -> {dst} @ {blob.find(a):#x}')
    return blob.replace(a, b)


def split_bin(path):
    d = open(path, 'rb').read()
    assert struct.unpack('<I', d[0x20:0x24])[0] == 0x8732DFE6, 'not an SD-card update .bin'
    tbl = struct.unpack('<10I', d[0x30:0x58])
    off = 0x230
    out = {}
    for name, ln in zip(['sys', 'dsp', 'rom', 'lnx', 'rfs'], tbl[0::2]):
        hdr = d[off:off + 256]
        crc, ver, date, blen, mem, flag, magic = struct.unpack('<7I', hdr[:28])
        assert magic == MAGIC
        body = d[off + 256:off + 256 + blen]
        assert zlib.crc32(body) & 0xFFFFFFFF == crc, name
        out[name] = (hdr, body)
        off += ln
    return out


def report(elf, title):
    print(title)
    imgs = parse(elf)
    begin, end = read_table(elf)
    for i, name in sorted(IDX.items()):
        hdr, body, ok = imgs[name]
        crc, ver, date, ln, mem, flag, magic = struct.unpack('<7I', hdr[:28])
        print(f'  {name}: @{begin[i]:#010x}-{end[i]:#010x} len={ln:#x} crc={crc:#010x} '
              f'{"OK" if ok else "CRC ERROR"} date={date >> 16}-{(date >> 8) & 255:02d}-{date & 255:02d} mem={mem:#x}')
    assert all(v[2] for v in imgs.values()), 'CRC error'
    return imgs


def main():
    ap = argparse.ArgumentParser(description='Build a service .elf for AmbaUSB (see the module docstring).')
    ap.add_argument('base', help='existing service ELF to start from')
    ap.add_argument('out', nargs='?', help='output ELF (not needed with --verify-only)')
    ap.add_argument('--bin', help='SD-card update file to take sys/dsp/rom/lnx/rfs from')
    ap.add_argument('--bld', help='bootloader body')
    ap.add_argument('--bst', help='bootstrap, 4096 bytes')
    ap.add_argument('--pba', help='firmware updater body')
    ap.add_argument('--pload', nargs=2, metavar=('OLD', 'NEW'),
                    help='PloadInfo (0x78 bytes from the user partition table @0x454): '
                         'the values now in the programmer, and the new ones')
    ap.add_argument('--nand', choices=[k for k in NAND if k != 'toshiba'], help='NAND parameter set to switch to')
    ap.add_argument('--verify-only', action='store_true', help='only list and CRC-check the images in BASE')
    a = ap.parse_args()

    elf = bytearray(open(a.base, 'rb').read())
    imgs = report(elf, f'Input: {a.base}')
    if a.verify_only:
        return
    if not a.out:
        ap.error('OUT is required unless --verify-only is given')
    new = {k: (v[0], v[1]) for k, v in imgs.items()}

    if a.bin:
        print(f'Taking sys/dsp/rom/lnx/rfs from {a.bin}')
        for name, (hdr, body) in split_bin(a.bin).items():
            new[name] = (hdr, body)
    if a.bld:
        body = open(a.bld, 'rb').read()
        print(f'Replacing BLD: {a.bld} ({len(body):#x} bytes)')
        new['bld'] = (mkhdr(new['bld'][0], body), body)
    if a.bst:
        body = open(a.bst, 'rb').read()
        assert len(body) == len(new['bst'][1]) == 0x1000, 'BST must be exactly 4096 bytes'
        print(f'Replacing BST: {a.bst} ({len(body):#x} bytes)')
        new['bst'] = (mkhdr(new['bst'][0], body), body)
    if a.pba:
        body = open(a.pba, 'rb').read()
        print(f'Replacing PBA: {a.pba} ({len(body):#x} bytes)')
        new['pba'] = (mkhdr(new['pba'][0], body, flag_from_len=True), body)
    if a.pload:
        old = struct.unpack('<30I', open(a.pload[0], 'rb').read()[:0x78])
        neu = struct.unpack('<30I', open(a.pload[1], 'rb').read()[:0x78])
        mp = {}
        for o, n in zip(old, neu):
            assert mp.setdefault(o, n) == n, f'ambiguous mapping for {o:#x}'
        mp = {o: n for o, n in mp.items() if o != n}
        # The programmer holds these values as constants in one data block; locate the block by its values.
        code = bytearray(elf[CODE_OFF:FW_OFF])
        hits = [i for i in range(0, len(code) - 3, 4) if struct.unpack_from('<I', code, i)[0] in mp]
        if not hits:
            raise SystemExit('PloadInfo: none of the OLD values were found in the programmer '
                             '(already patched, or OLD does not belong to this ELF)')
        lo, hi = min(hits), max(hits)
        assert hi - lo < 0x80, f'PloadInfo constants are not in one block ({lo:#x}..{hi:#x})'
        assert set(struct.unpack_from('<I', code, i)[0] for i in hits) == set(mp), \
            'some OLD value is missing from the programmer'
        for i in hits:
            v = struct.unpack_from('<I', code, i)[0]
            struct.pack_into('<I', code, i, mp[v])
        print(f'  programmer: PloadInfo rewritten, {len(hits)} words in {CODE_OFF + lo:#x}..{CODE_OFF + hi:#x}: ' +
              ', '.join(f'{o:#x}->{n:#x}' for o, n in mp.items()))
        elf[CODE_OFF:FW_OFF] = code
    if a.nand:
        code = bytes(elf[CODE_OFF:FW_OFF])
        code = patch_nand(code, 'toshiba', a.nand, 'programmer')
        elf[CODE_OFF:FW_OFF] = code
        for name in ('bld', 'pba'):
            hdr, body = new[name]
            if body.count(struct.pack('<11I', *NAND[a.nand])) == 1 and body.count(struct.pack('<11I', *NAND['toshiba'])) == 0:
                print(f'  {name}: already has {a.nand} parameters')
                continue
            body = patch_nand(body, 'toshiba', a.nand, name)
            new[name] = (mkhdr(hdr, body), body)

    # new layout
    begin, end = [0] * 11, [0] * 11
    rev = {v: k for k, v in IDX.items()}
    fw = bytearray(FW_SIZE)
    addr = 0x08023000
    for name in ORDER:
        hdr, body = new[name]
        i = rev[name]
        begin[i] = addr
        end[i] = addr + 0x100 + rup(0x100 + len(body), 0x800)
        o = addr - FW_BASE
        if end[i] + 0x700 - FW_BASE > FW_SIZE:
            raise SystemExit('the images do not fit into the original .fwdata size')
        fw[o:o + 256] = hdr
        fw[o + 256:o + 256 + len(body)] = body
        addr = end[i] + 0x700
    elf[FW_OFF:FW_OFF + FW_SIZE] = fw
    o = CODE_OFF + (TABLE - CODE_BASE)
    elf[o:o + 88] = struct.pack('<22I', *(begin + end))

    open(a.out, 'wb').write(elf)
    report(open(a.out, 'rb').read(), f'Output: {a.out}')
    print('size', len(elf))


if __name__ == '__main__':
    main()
