# Firmware analysis helpers

Česky: [README.cs.md](README.cs.md)

Small scripts for reading the firmware images. They work on files only; none of them talks to a
camera. How they were used, and the addresses found with them, is in
[docs/firmware-analysis.md](../../docs/firmware-analysis.md).

Requirements: Python 3, and for `dis32.sh` the Apple command line tools (`clang` with the ARM target
and `objdump`). Other LLVM installations should work but were not tried.

| File | Usage | What it does |
|---|---|---|
| `dis32.sh` | `dis32.sh IMAGE BASE START END` | Disassembles an address range of an ARM32 image, e.g. `./dis32.sh sys.bin 0x20000 0x38514 0x38600` |
| `strs.py` | `strs.py IMAGE LISTING [BASE]` | Annotates a `dis32.sh` listing: resolves `movw`/`movt` pairs to addresses and shows the string at each address |
| `xref32.py` | `xref32.py IMAGE BASE ADDR_OR_STRING...` | Finds references to an address or string in an ARM32 image (`movw`/`movt` pairs and literal words) |
| `blxref.py` | `blxref.py IMAGE BASE HEXADDR...` | Finds the `bl`/`b` instructions of an ARM32 image that branch to an address: who calls this function |
| `constxref.py` | `constxref.py IMAGE BASE HEXCONST...` | Finds where a 32-bit constant, such as a message number, is built (`movw`/`mov` + `movt`) or stored as a literal |
| `xref.py` | `xref.py IMAGE BASE STRING...` | The same for an AArch64 image such as the bootloader (ADRP+ADD, ADR, 64-bit pointers) |
| `dis.py` | `dis.py LISTING START END` | Prints an address range of a tab-separated disassembly listing in two columns |
| `declog.py` | `declog.py DIR [N]` | Decodes the RTOS log ring buffer saved from RAM by `sdcard/webcam/autoexec-diag.ash` into `DIR/logN.flat.txt` |

The images themselves are not in this repository. `sys.bin` comes out of the vendor's update file with
`tools/service-elf/fwsplit.py`; the bootloader comes out of a boot-area dump with
`tools/service-elf/bootarea_split.py`.

Typical session on the `sys` image (ARM32, load address `0x20000`):

```sh
python3 ../service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/        # -> fw/sys.bin
python3 xref32.py fw/sys.bin 0x20000 "rec_connected_cam_usb_connect"    # where is the string used?
./dis32.sh fw/sys.bin 0x20000 0x38514 0x38700 > f74.txt                 # disassemble around a hit
python3 strs.py fw/sys.bin f74.txt                                      # which strings does it touch?
```

Do not publish long disassembly listings of the vendor's code. Short excerpts that illustrate a point
are a different matter.
