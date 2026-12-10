# Boot chain and NAND layout

Česky: [boot-chain-and-nand.cs.md](boot-chain-and-nand.cs.md)

Applies to firmware V0.2.5 on the 256 MB NAND variant. Values marked "observed" were read from one
working camera; the names of fields that the vendor does not document are our reading of the data.

## Boot chain

| Stage | Where it lives | Loaded to | Notes |
|---|---|---|---|
| Boot ROM | In the SoC, mapped at `0xffff0000` | – | Reads the straps. Boots from NAND, or enters the USB mode when the service contacts are shorted at power-on |
| BST (bootstrap) | NAND block 0, pages 0–1 (4096 bytes) | – | Brings up clocks and DRAM. Contains the DDR settings, which differ between hardware builds |
| BLD (bootloader) | NAND blocks 2–3 | `0x10000000` | AArch64. Reads both partition tables, loads ATF and the system |
| ATF (ARM Trusted Firmware) | NAND blocks 12–19 | `0x4000` | The bootloader prints "Enter ATF" before jumping to it |
| SYS (RTOS system) | from NAND block 20 | `0x20000` | ARM32 code. Copied from flash to RAM according to the **load map** in the user partition table |
| Linux kernel and root file system | their own partitions | kernel at `0x3a680000` | Runs next to the RTOS; root is a squashfs on `mtdblock5`. How and when it is started was not looked into |
| PBA (firmware updater) | NAND blocks 4–11 | `0x20000` | Started instead of the system when `BldMagicCode` in the user partition table asks for it |

`BldMagicCode` is the word at offset `0x08` of the user partition table. It was `0xffffffff` (normal
boot) on both cameras, so a stuck "update mode" was not the reason the broken one stayed dead.

## NAND layout

Erase blocks are 128 KiB (`0x20000`), pages 2048 bytes.

| Blocks | Offset | Content | Linux MTD |
|---|---|---|---|
| 0 | `0x000000` | BST in pages 0–1, system partition table in page 2 (`0x1000`) | – |
| 1 | `0x020000` | User partition table | `mtd0` VENDOR_DATA |
| 2–3 | `0x040000` | BLD | – |
| 4–11 | `0x080000` | PBA | – |
| 12–19 | `0x180000` | ATF | – |
| from 20 | `0x280000` | SYS_SW, `0x2a00000` | `mtd1` |
| | `0x2c80000` | DSP_uCode, `0x600000` | `mtd2` |
| | `0x3280000` | SYS_DATA (the `rom` image), `0x3000000` | `mtd3` |
| | `0x6280000` | LINUX_Kernel, `0xa00000` | `mtd4` |
| | `0x6c80000` | LINUX_RFS, `0x3c00000` | `mtd5` |
| | `0xa880000` | LINUX_HIBER_IMG, `0x3040000` | `mtd6` |
| | `0xd8c0000` | VIDEO_REC_IDX, `0xd80000` | `mtd7` |
| | `0xe640000` | CALIB, `0x280000` | `mtd8` |
| | `0xe8c0000` | USER_SETTING, `0x1c0000` | `mtd9` |
| | `0xea80000` | DRIVE_A, `0x680000` | `mtd10` |
| | `0xf100000` | DRIVE_B, `0x680000` | `mtd11` |

The MTD list is from the kernel log of the working camera. The bad-block table sits at the end of the
chip (the kernel finds it at pages 131008 and 130944).

The first 20 blocks are invisible from Linux. They can be read in the boot-ROM USB mode
([reading-nand-over-usb.md](reading-nand-over-usb.md)).

On the working camera CALIB held three pages of data and USER_SETTING one page.

## System partition table (block 0, offset 0x1000)

Observed entries on the working camera:

| Name | Start block | Blocks | Load address | Length | CRC-32 |
|---|---|---|---|---|---|
| BOOTSTRAP | 0 | 1 | – | `0x1000` | `aa01fad4` |
| BOOTLOADER | 2 | 2 | `0x10000000` | `0x25338` | `a3b3b543` |
| FW_UPDATER | 4 | 8 | `0x20000` | `0x53f40` | `754477b4` |
| ARM_TRUST_FW | 12 | 8 | `0x4000` | `0x5020` | `5057c121` |
| HYPERVISOR | 20 | – | – | – | – |

The CRC is a plain CRC-32 of the image body. `tools/service-elf/bootarea_split.py` reads this table,
cuts the images out of a dump and checks them; that all four CRCs match is the evidence that the entry
layout is understood well enough for this purpose.

## User partition table (block 1)

2048 bytes. What is known:

| Offset | Content |
|---|---|
| `0x04` | Magic `0x8732dfe6` (the same magic as in the header of an SD-card update file) |
| `0x08` | `BldMagicCode`; `0xffffffff` = boot the system |
| from `0x14` | Partition names and geometry (VENDOR_DATA, SYS_SW, DSP_uCode, SYS_DATA, …) |
| `0x454` | **PloadInfo**, the system load map: 30 words, `0x78` bytes |

## The load map (PloadInfo)

The bootloader copies the system from flash to RAM as this map tells it. The map belongs to one
specific build of the `sys` image. The same 30 words are in the header of the SD-card update file at
offset `0x1b8`, with one exception noted below.

Values for V0.2.5, as read from the working camera, next to the map the service ELF's programmer
writes on its own (it belongs to the older system inside that ELF):

| Word | Offset | Meaning | V0.2.5 (correct) | Service ELF default |
|---|---|---|---|---|
| 0 | `+0x00` | load base (our reading) | `0x20000` | `0x20000` |
| 1–5 | `+0x04` | end of the read-only part | `0x6207a0` | `0x61ec00` |
| 6 | `+0x18` | start of the read-write part | `0x69f000` | `0x69d000` |
| 7–11 | `+0x1c` | end of the system | `0x15e5780` | `0x15e37c0` |
| 12 | `+0x30` | length of the read-only part | `0x600798` | `0x5fec00` |
| 18 | `+0x48` | length of the read-write part | `0xf4677c` | `0xf467b8` |
| 24 | `+0x60` | LinkerStubStart | `0x419f88` | `0x41a0b0` |
| 25 | `+0x64` | unknown | `0x18` | `0x18` |
| 26 | `+0x68` | DspBufStart | `0x621000` | `0x61f000` |
| 27 | `+0x6c` | DspBufSize | `0x12a38` | `0x12a38` |

All other words are zero. Two observations that make a quick sanity check:

- "End of the system" minus the load base equals the length of the `sys` image body:
  `0x15e5780 − 0x20000 = 0x15c5780`, which is the length in the V0.2.5 image header. The service ELF's
  default gives `0x15c37c0`, the length of the system that came inside that ELF.
- The update file header has `0x7d160` in word 27 where the camera has `0x12a38`. The project used the
  camera's value.

With a map that does not belong to the flashed system, the system is loaded shifted and incomplete and
cannot run, while everything the flashing tool verifies is correct. This is what kept the broken
camera dead through two flashing attempts; see [unbricking.md](unbricking.md).

`tools/service-elf/pload.py` prints and compares the map from any of its sources.

## Image headers and the update file

Every image (in the service ELF and in the update file) is preceded by a 256-byte header that starts
with seven little-endian words:

| Word | Content |
|---|---|
| 0 | CRC-32 of the body |
| 1 | version |
| 2 | date (`year << 16 \| month << 8 \| day`) |
| 3 | body length |
| 4 | load address |
| 5 | flags |
| 6 | magic `0xa324eb90` |

The SD-card update file (`*_FWUPDATE.bin`):

| Offset | Content |
|---|---|
| `0x20` | Magic `0x8732dfe6` |
| `0x24` | A checksum word |
| `0x30` | Table of (length, CRC) pairs for `sys`, `dsp`, `rom`, `lnx`, `rfs`; the lengths include the 256-byte headers |
| `0x1b8` | PloadInfo, 30 words |
| `0x230` | The five images, one after the other, each with its header |

It is accompanied by `*_CHECK.ch`: the MD5 of the update file with the byte order swapped inside each
32-bit word (`tools/service-elf/make_check.py`).

Images in `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 (48,823,992 bytes), as printed by
`tools/service-elf/fwsplit.py`:

| Image | Body length | CRC-32 | Load address |
|---|---|---|---|
| `sys` | `0x15c5780` | `021c6c32` | `0x20000` |
| `dsp` | `0x3c0800` | `ce8d51cf` | – |
| `rom` | `0x4a7800` | `867f70e0` | – |
| `lnx` | `0x649008` | `c788cbe6` | `0x3a680000` |
| `rfs` | `0xa19000` | `3eb045ff` | – |

These five were compared with the working camera's partitions `mtd1`–`mtd5` and found identical.
