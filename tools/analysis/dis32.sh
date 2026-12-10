#!/bin/bash
# dis32.sh IMAGE BASE START END
# Disassemble a range of an ARM32 image (addresses in hex, e.g. 0x38514) with clang + objdump.
# IMAGE is a raw image body such as sys.bin, BASE its load address (0x20000 for the V0.2.5 sys image).
# The bytes are turned into .long directives, assembled into a throw-away object and disassembled,
# so no cross toolchain is needed. Works on files only.
[ $# -eq 4 ] || { sed -n '2,6p' "$0" >&2; exit 2; }
IMG="$1"; BASE=$(($2)); S=$(($3)); E=$(($4)); T=$(mktemp -d)
python3 -I -c "
import struct,sys
d=open(sys.argv[1],'rb').read()[$S-$BASE:$E-$BASE]
print('.text\n.arm\n'+'\n'.join('.long 0x%08x'%w for w in struct.unpack('<%dI'%(len(d)//4),d)))" "$IMG" > "$T/a.s"
clang -c -target armv7-none-eabi -o "$T/a.o" "$T/a.s" && objdump -d --no-show-raw-insn --adjust-vma=$S "$T/a.o" | grep -E '^ *[0-9a-f]+:' | sed -E 's/^ +//'
rm -rf "${T:?}"
