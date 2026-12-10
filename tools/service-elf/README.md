# Service ELF and firmware file tools

Česky: [README.cs.md](README.cs.md)

Python scripts that work on files only. None of them talks to a camera. Python 3, standard library.
The full procedure is in
[docs/building-the-service-elf.md](../../docs/building-the-service-elf.md).

| File | What it does |
|---|---|
| `build_elf.py` | Builds a service `.elf` for AmbaUSB from an existing one: swaps in `sys/dsp/rom/lnx/rfs` from an SD-card update file, replaces BLD, BST and PBA, switches the NAND parameter set and rewrites the load map (PloadInfo) in the built-in programmer. `--verify-only` lists and CRC-checks the images of an ELF. |
| `pload.py` | Shows, extracts and compares the load map from a partition table, a boot-area dump, an update file header, a raw 0x78-byte file or a text file. |
| `pload_service_elf_old.txt` | The load map the unmodified base ELF writes (30 words). Input for `build_elf.py --pload` as the OLD side. |
| `bootarea_split.py` | Cuts BST, BLD, PBA, ATF, both partition tables and the load map out of a boot-area dump made by `tools/stub/run_cam.sh`, checking each image against the CRC in the partition table. |
| `fwsplit.py` | Splits an SD-card update file into `sys/dsp/rom/lnx/rfs` (`.hdr` + `.bin`), checking CRCs. |
| `fwscan.py` | Prints the header and partition table of an update file and looks for filesystem magics. |
| `make_check.py` | Creates the `*_CHECK.ch` file that goes with a `*_FWUPDATE.bin` (MD5 with the bytes swapped inside each 32-bit word). |

`build_elf.py` and `fwscan.py` are the scripts used in the project (messages translated). `pload.py`,
`bootarea_split.py` and `fwsplit.py` were written for this repository to replace steps that had been
done by hand; they were checked against the project's files (same bytes out, same final ELF) but have
not been through a flashing session of their own.

## Files you have to bring

None of these may be committed; `.gitignore` keeps them out.

| File | Where it comes from | Reference values |
|---|---|---|
| Base service ELF `SJ10Pro_V0.1.0N_20220423.elf` | A service package for the SJ10 Pro ("N" version) that circulates among owners; the project notes do not record its source. | 51,935,875 bytes, SHA-256 `484a025b8e82bf9db19dea4df31dbeef58a47db60148369bd30372ce7289ee73` |
| `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 (2023.04.21) | SJCAM's firmware download for the SJ10 Pro Dual Screen | 48,823,992 bytes, SHA-256 `79780061a3733ad60942bb0dd1a1d8ea8ea6000ced9cdc94cf07f08c3de95e5b` |
| `bld.bin`, `bst.bin`, `pba.bin` | A **working camera of the same hardware variant** (boot-area dump, then `bootarea_split.py`) | BLD `0x25338` bytes CRC `a3b3b543`; BST `0x1000` bytes CRC `aa01fad4`; PBA `0x53f40` bytes CRC `754477b4` |
| New load map | `pload.py extract` from the update file (with `--dsp-buf-size 0x12a38`) or from the working camera's partition table | see `pload.py show` |

The two SHA-256 values were computed from the project's copies of those files. The BST carries DDR
settings; whether the values of our donor camera suit other units is unknown.

## Quick reference

```sh
# what is in an ELF / an update file
python3 build_elf.py BASE.elf --verify-only
python3 fwscan.py SJ10PRO_Dual_FWUPDATE.bin

# boot images and partition tables out of a dump
python3 bootarea_split.py dump/data.bin parts/

# the load map
python3 pload.py show parts/userptb.bin
python3 pload.py extract SJ10PRO_Dual_FWUPDATE.bin pload_new.bin --dsp-buf-size 0x12a38
python3 pload.py extract pload_service_elf_old.txt pload_old.bin
python3 pload.py diff pload_new.bin parts/userptb.bin

# the service ELF
python3 build_elf.py BASE.elf OUT.elf --bin SJ10PRO_Dual_FWUPDATE.bin \
    --bld parts/bld.bin --bst parts/bst.bin --pba parts/pba.bin \
    --pload pload_old.bin pload_new.bin --nand kioxia
```

## Safety

These scripts cannot harm a camera. The ELF they produce can: AmbaUSB's programmer **erases the whole
flash** before writing. Flash only a camera that is already broken, and only after reading
[docs/unbricking.md](../../docs/unbricking.md).
