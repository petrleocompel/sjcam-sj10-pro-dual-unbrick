# Building the service ELF

Česky: [building-the-service-elf.cs.md](building-the-service-elf.cs.md)

AmbaUSB flashes a camera from a single `.elf` file that contains a programmer and all firmware images.
`tools/service-elf/build_elf.py` takes an existing service ELF and replaces parts of it. This page
shows how the file that revived the camera ("D") was built, and how to check the result.

Nothing on this page touches a camera. All scripts work on files.

## Inputs

Keep these outside the repository or in `./work/`, which git ignores.

| File | Source | Check |
|---|---|---|
| `SJ10Pro_V0.1.0N_20220423.elf` (base) | A service package for the SJ10 Pro "N" that circulates among owners. The project notes do not record where it came from | 51,935,875 bytes, SHA-256 `484a025b8e82bf9db19dea4df31dbeef58a47db60148369bd30372ce7289ee73` |
| `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 | SJCAM's firmware download for the Dual Screen model | 48,823,992 bytes, SHA-256 `79780061a3733ad60942bb0dd1a1d8ea8ea6000ced9cdc94cf07f08c3de95e5b` |
| `bld.bin` | Working camera, NAND blocks 2–3 | `0x25338` bytes, CRC-32 `a3b3b543` |
| `bst.bin` | Working camera, NAND block 0, first 4096 bytes | CRC-32 `aa01fad4` |
| `pba.bin` | Working camera, NAND blocks 4–11 | `0x53f40` bytes, CRC-32 `754477b4` |

The two SHA-256 values were computed from the project's copies. The CRCs are those of our donor
camera. Yours may legitimately differ, above all the BST, which carries DDR settings.

`build_elf.py` has the layout of this one base ELF built in (file offsets of `.text` and `.fwdata`,
the address of the image table). It checks the image magics, sizes and CRCs when it opens the file and
stops if they do not fit. The project's material also contained a "pseudo N" ELF for the Dual Screen model
(SHA-256 `54316c9d…`); that one was flashed as it was in the first attempt and was not used as a base.

### Getting BLD, BST and PBA

Read the boot area of the working camera in the boot-ROM USB mode
([reading-nand-over-usb.md](reading-nand-over-usb.md)), then:

```sh
python3 tools/service-elf/bootarea_split.py work/donor/data.bin work/donor/parts
```

```
BOOTSTRAP     block 0 (+1) len=0x1000 mem=0x0 crc=aa01fad4 OK
BOOTLOADER    block 2 (+2) len=0x25338 mem=0x10000000 crc=a3b3b543 OK
FW_UPDATER    block 4 (+8) len=0x53f40 mem=0x20000 crc=754477b4 OK
ARM_TRUST_FW  block 12 (+8) len=0x5020 mem=0x4000 crc=5057c121 OK
HYPERVISOR    block 20: no image length recorded, skipped
user partition table: magic OK, BldMagicCode=ffffffff, pload.bin written
```

### Getting the two load maps

`--pload` needs the map the programmer writes now (OLD) and the one that fits the `sys` image you are
going to flash (NEW).

```sh
cd tools/service-elf
python3 pload.py extract pload_service_elf_old.txt ../../work/pload_old.bin
python3 pload.py extract ../../work/SJ10PRO_Dual_FWUPDATE.bin ../../work/pload_new.bin --dsp-buf-size 0x12a38
```

The NEW map made this way is byte-identical with the one in the working camera's user partition table
(`parts/pload.bin`), so with a donor at hand you can use that file directly. In the project the OLD
map was read back from the broken camera after the second flashing attempt; the text file holds the
same 30 words.

## Build

One command:

```sh
python3 tools/service-elf/build_elf.py work/SJ10Pro_V0.1.0N_20220423.elf work/SJ10Pro_V0.2.5_D.elf \
    --bin  work/SJ10PRO_Dual_FWUPDATE.bin \
    --bld  work/donor/parts/bld.bin \
    --bst  work/donor/parts/bst.bin \
    --pba  work/donor/parts/pba.bin \
    --pload work/pload_old.bin work/pload_new.bin \
    --nand kioxia
```

Expected output (input listing shortened):

```
Input: work/SJ10Pro_V0.1.0N_20220423.elf
  bst: @0x08023000-0x08024900 len=0x1000 crc=0xc9471986 OK date=2022-04-23 mem=0x0
  bld: @0x08025000-0x0804a900 len=0x25338 crc=0x74489026 OK date=2022-04-23 mem=0x10000000
  ...
Taking sys/dsp/rom/lnx/rfs from work/SJ10PRO_Dual_FWUPDATE.bin
Replacing BLD: work/donor/parts/bld.bin (0x25338 bytes)
Replacing BST: work/donor/parts/bst.bin (0x1000 bytes)
Replacing PBA: work/donor/parts/pba.bin (0x53f40 bytes)
  programmer: PloadInfo rewritten, 15 words in 0x316d8..0x31718: 0x61ec00->0x6207a0, 0x69d000->0x69f000, 0x15e37c0->0x15e5780, 0x5fec00->0x600798, 0xf467b8->0xf4677c, 0x41a0b0->0x419f88, 0x61f000->0x621000
  programmer: NAND parameters toshiba -> kioxia @ 0x1e880
  bld: already has kioxia parameters
  pba: already has kioxia parameters
Output: work/SJ10Pro_V0.2.5_D.elf
  bst: @0x08023000-0x08024900 len=0x1000 crc=0xaa01fad4 OK date=2022-04-23 mem=0x0
  bld: @0x08025000-0x0804a900 len=0x25338 crc=0xa3b3b543 OK date=2022-04-23 mem=0x10000000
  pba: @0x0804b000-0x0809f900 len=0x53f40 crc=0x754477b4 OK date=2022-04-23 mem=0x20000
  atf: @0x080a0000-0x080a5900 len=0x5020 crc=0x5057c121 OK date=2022-04-06 mem=0x4000
  sys: @0x080a6000-0x0966c100 len=0x15c5780 crc=0x021c6c32 OK date=2023-04-21 mem=0x20000
  rom: @0x09a2e000-0x09ed6100 len=0x4a7800 crc=0x867f70e0 OK date=2023-04-21 mem=0x0
  dsp: @0x0966c800-0x09a2d900 len=0x3c0800 crc=0xce8d51cf OK date=2023-04-21 mem=0x0
  lnx: @0x09ed6800-0x0a520100 len=0x649008 crc=0xc788cbe6 OK date=2023-04-21 mem=0x3a680000
  dtb: @0x0a520800-0x0a526900 len=0x5a01 crc=0xe3d78d23 OK date=2022-04-06 mem=0x3a680000
  rfs: @0x0a527000-0x0af40900 len=0xa19000 crc=0x3eb045ff OK date=2023-04-21 mem=0x0
size 51935875
```

With exactly the inputs listed above, the output has SHA-256
`facdbc479d1e7146718498abda02da03345ad3efcd6348eccf4751b70a6e03c1`. That is the file that was flashed
and booted. With a BST, BLD or PBA from another camera your hash will differ; compare the CRC column
with your donor's values instead.

Historically the file was built in three steps: B (`--bin --bld --nand kioxia`), then C from B
(`--bst --pba`), then D from C (`--pload`). The single command gives the same bytes; this was checked
when the repository was put together, as was each intermediate step (B `b94d97de…`, C `db37e504…`).

## What each option does

| Option | Effect |
|---|---|
| `--bin FILE` | Takes `sys`, `dsp`, `rom`, `lnx`, `rfs` with their headers from an SD-card update file. `atf` and `dtb` stay as they are in the base |
| `--bld FILE` | Replaces the bootloader body and recalculates its header (length, CRC) |
| `--bst FILE` | Replaces the bootstrap; must be exactly 4096 bytes |
| `--pba FILE` | Replaces the firmware updater; the header's flag word is derived from the length |
| `--pload OLD NEW` | Finds the block of constants in the programmer that hold the OLD load map and replaces every word that differs with its NEW value. Stops if the constants are not found in one block or a value is missing |
| `--nand kioxia` | Replaces an 11-word NAND parameter set in the programmer and, where still present, in BLD and PBA. "toshiba" and "kioxia" are this script's labels for the set in the base ELF and the set found in the working camera's bootloader |
| `--verify-only` | Lists the images of an ELF and checks their CRCs; writes nothing |

The images are laid out again from the start of `.fwdata` and the programmer's table of image
addresses is rewritten. The total size of `.fwdata` cannot grow; the script stops if the images do not
fit.

## Checking the result before flashing

```sh
python3 tools/service-elf/build_elf.py work/SJ10Pro_V0.2.5_D.elf --verify-only
python3 tools/service-elf/pload.py show work/pload_new.bin
```

1. All ten images report `OK`.
2. The build log contains `PloadInfo rewritten, 15 words`. If you build without `--pload`, the file
   will flash and verify perfectly and the camera will not boot.
3. In `pload.py show`, "end of system − load base" equals the `sys` length in the listing
   (`0x15c5780` for V0.2.5).
4. BST, BLD and PBA show the CRCs of your donor's images.

Running `--pload` on an ELF that is already patched stops with "none of the OLD values were found".
That is the quickest way to tell a patched file from an unpatched one.

## Limits

- The recipe was used for one firmware (V0.2.5) on one hardware variant. For another `sys` image you
  need that image's load map. Its DspBufSize word is an open point: the update file header and the
  camera disagree, and for V0.2.5 the camera's value happens to be the one the programmer already
  had. Which is right for other versions is unknown.
- The base ELF's ATF and device tree (`dtb`) are kept. They carried the same CRCs as what was read
  from the working camera's ATF partition (`5057c121`); the device tree was not compared.
- A build for the CT/RTL family was not attempted.

Continue with [unbricking.md](unbricking.md).
