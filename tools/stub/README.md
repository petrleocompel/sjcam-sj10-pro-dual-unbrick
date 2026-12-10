# Stub: running the camera's own bootloader routines from the boot-ROM USB mode

Česky: [README.cs.md](README.cs.md)

The boot ROM can read and write memory and jump to an address. It cannot read the NAND flash. The
camera's bootloader (BLD) can. The stub loads a patched copy of the BLD into RAM, calls a few of its
routines and returns to the ROM, so the results can be read back over USB. That is how the NAND ID and
the first 2.5 MB of flash (boot area and both partition tables) were read from a camera that did not
boot. Background and pitfalls: [docs/reading-nand-over-usb.md](../../docs/reading-nand-over-usb.md).

**Everything here is specific to one bootloader build**: SJ10 Pro Dual Screen, firmware V0.2.5,
Kioxia 256 MB NAND, BLD length `0x25338`, CRC-32 `a3b3b543`. The routine addresses in `stub.s` and the
patch offsets in `patch_bld.py` are meaningless for any other build.

## Files

| File | What it is | Effect on the camera |
|---|---|---|
| `stub.s` | AArch64 source of the stub (runs at `0x10900000`, EL3). Saves the ROM's context, runs the stage selected at `0x109f8000`, restores the context and returns. | Runs in RAM. Stages 1, 3, 4, 5 read the NAND. No stage writes it. |
| `asm.sh` | `./asm.sh NAME` assembles `NAME.s` into a flat `NAME.bin` with clang (Apple toolchain; it parses the Mach-O object). | None (local build) |
| `patch_bld.py` | Makes the RAM-only test copy of the BLD: console into a RAM log, bounded waits, **NAND erase and program disabled**, hooks before the jumps to ATF and kernel. Refuses any input that is not the expected BLD. | None (works on files) |
| `run_cam.sh` | The whole procedure: wait for a fresh USB-mode connection, initialise DRAM, upload BLD copy and stub, read pages 0–1279, download them. Optional `log` and `boot` modes. | **Talks to the camera.** Reads flash, writes RAM only. |
| `st.py` | Decodes the stub's state block (`stN.bin`) and, optionally, the captured console log. | None (works on files) |
| `t1.s` | First test payload: records the environment the ROM provides (exception level, stack pointer, link register) and returns. | Runs in RAM |

## Prepare

You need three things that are not in this repository:

1. `bld.bin`: the bootloader body of your camera's firmware. From a working camera of the same variant
   you get it out of a boot-area dump with `tools/service-elf/bootarea_split.py`. To make the first
   dump you already need the BLD, so the very first copy has to come from somewhere else. In this
   project it started as a RAM dump of a running camera, where the bootloader stays at `0x10000000`
   (see [docs/sd-card-scripting.md](../../docs/sd-card-scripting.md)). That dump is not usable as it
   is: 223 bytes in the data area (`0x230b1`–`0x240cd`) had changed at run time. How they were
   restored is not recorded; the result later proved byte-identical with the copy read from NAND.
2. The DRAM init script `h22_lpddr3_456MHz.ads` from the vendor's AmbaUSB 4.0.8
   (`AmbaUSB.app/Contents/Resources/ambausb-4.0.8/platform/S5L/ads/`).
3. `../bootrom-usb/amba_exec`, built with `make -C ../bootrom-usb`.

```sh
./asm.sh stub                                   # -> stub.bin (4096 bytes)
python3 patch_bld.py bld.bin bld_test.bin       # hooks before ATF and kernel
python3 patch_bld.py bld.bin bld_boot.bin --boot  # only needed for the "boot" mode
```

`run_cam.sh` expects `stub.bin`, `bld_test.bin` and `bld_boot.bin` next to itself. They are ignored by
git; do not commit them.

## Run

```sh
./run_cam.sh OUTDIR          # read the boot area
./run_cam.sh OUTDIR log      # ... then run the bootloader's main() and fetch its console output
./run_cam.sh OUTDIR boot     # ... then try to start the bootloader from RAM
```

Start the script with the camera unplugged (or plugged: it first waits until the device disappears),
then connect the camera in boot-ROM USB mode. Do not touch it until the script announces the end. The
plain read takes about six minutes. Environment variables: `ADS=/path/file.ads`,
`AMBA_EXEC=/path/amba_exec`, `QUIET=1` (no spoken prompts).

Output in `OUTDIR`:

| File | Content |
|---|---|
| `run.log` | Everything the script did, with the decoded state after each stage |
| `data.bin` | Pages 0–1279 = the first `0x280000` bytes of flash (blocks 0–19) |
| `spare.bin` | 128 spare bytes per page |
| `status.bin` | One byte per page: return value of the bootloader's read routine, 0 = no error |
| `st4.bin`, `st5.bin`, `st2.bin`, `st6.bin` | Raw state block after the respective stage |
| `log2.bin` / `log6.bin` | Captured bootloader console (modes `log` / `boot`) |

Then cut the dump apart:

```sh
python3 ../service-elf/bootarea_split.py OUTDIR/data.bin OUTDIR/parts
```

## Stages

The stage number is the word at `0x109f8000`.

| Stage | What it does | Status |
|---|---|---|
| 1 | Pin setup, NAND reset, READ ID | Works |
| 4 | Clock tables, then page reads | Works, on both cameras |
| 5 | Page reads after the bootloader's complete clock setup | Never tried (only the fallback in `run_cam.sh`) |
| 3 | Page reads without the clock tables | Does not work: the read never finishes (exit code `0x22`) |
| 2 | The bootloader's `main()` with the console captured | Runs, but the ROM hung afterwards. The fix in the stub (saving and restoring the timer) is **untested** |
| 6 | Jump to the bootloader's entry point (boot from RAM) | A healthy camera does not boot this way either, so the test says nothing |

## Safety rules

- The patched BLD copy has erase and program disabled. `run_cam.sh` never asks for them. Keep it that
  way: **never call the bootloader's erase (`0x1890`) or program (`0x1ba8`) routines.**
- A working camera is for reading only. `run_cam.sh` was run once on the working camera, in `boot`
  mode: the read succeeded, the boot from RAM did not happen, and the owner reports that the camera
  still powers on normally.
- While the stub runs, send nothing over USB. The script waits a fixed time for that reason.
- Close AmbaUSB, Wattson, Helium, adb and similar programs first. If AmbaUSB must stay open with a
  working camera attached in USB mode, do not click its download (arrow) button.
- If the ROM stops answering, unplug and re-enter the USB mode.
