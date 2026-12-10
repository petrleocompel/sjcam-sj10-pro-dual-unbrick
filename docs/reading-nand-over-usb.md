# Reading NAND from the boot-ROM USB mode

Česky: [reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md)

The boot ROM gives you memory access and a call instruction, nothing more
([boot-rom-usb-mode.md](boot-rom-usb-mode.md)). To read the flash of a camera that does not boot, the
project loads the camera's own bootloader into RAM and calls its NAND routines one at a time through a
small stub. The files are in [tools/stub](../tools/stub/).

This reads only. No stage erases or programs the flash, and the bootloader copy used has both
operations patched out.

**Specific to one bootloader**: V0.2.5, Kioxia 256 MB NAND, length `0x25338`, CRC-32 `a3b3b543`.
`patch_bld.py` refuses anything else.

## What was achieved with it

- NAND ID of the dead camera: `98 DA 90 15 76`, the same chip as in the working one.
- The first 2.5 MB of flash (blocks 0–19: BST, both partition tables, BLD, PBA, ATF) read from both
  cameras with zero page errors, about six minutes per run.
- Proof that the flash content after a flashing attempt matched the service file byte for byte.
- The stale load map in the user partition table
  ([boot-chain-and-nand.md](boot-chain-and-nand.md#the-load-map-ploadinfo)).

## How it works

```
host                                 camera RAM
────                                 ──────────
amba_exec ads  ──────────────────►   DRAM controller registers (RAM becomes usable)
amba_exec load ──────────────────►   0x10000000  patched bootloader copy (bld_test.bin)
amba_exec load ──────────────────►   0x10900000  stub.bin
amba_exec w    ──────────────────►   0x109f8000  stage number, 0x109f8300 first page, 0x109f8308 page count
amba_exec jump 0x10900000        ►   stub saves the ROM's registers, runs the stage, restores, returns
            (wait, send nothing)
amba_exec dump ◄──────────────────   0x109f8000  state block
amba_exec dump ◄──────────────────   0x11000000 page data, 0x11800000 spare, 0x11900000 status
```

### Memory map

| Address | Use |
|---|---|
| `0x10000000` | Bootloader copy (its normal load address) |
| `0x10900000` | Stub (4096 bytes), entry at offset 0 |
| `0x109f0000` | Top of the stub's stack |
| `0x109f8000` | State block (`STATE`) |
| `0x10a00000` | Captured console output, up to `0x10000` bytes |
| `0x11000000` | Page data, `0x800` bytes per page |
| `0x11800000` | Spare areas, `0x80` bytes per page |
| `0x11900000` | One status byte per page (return value of the read routine; 0 = good) |

### What the stub does around a stage

On entry it saves all general registers and the EL3 system registers the bootloader may change
(SCTLR, SCR, CPTR, VBAR, TCR, TTBR0, MAIR, stack pointers, DAIF) and the timer control word at
`0xec170258`. It installs its own exception vectors and stack and clears the bootloader's BSS. On exit
it flushes the data cache if the bootloader switched it on, restores everything, switches the
interrupt controller off (the ROM has no handlers) and returns to the ROM with interrupts masked.

### Patches in the bootloader copy

`patch_bld.py` redirects a few places of the copy to entry points at the start of the stub:

| BLD offset | Change | Why |
|---|---|---|
| `0x36f0` | UART write → RAM log | There is no serial console; the output can be read over USB |
| `0x0830`, `0x0360`, `0x0798` | Waits for NAND and other interrupt flags → bounded loops in the stub | An endless wait would lose the USB session; a timeout returns an error code |
| `0x739c` | NOP | Keeps the stub's exception vectors in place |
| `0x850c` | Branch | Ignores console keys |
| `0x8544`, `0x8538` | → stub | The bootloader reached its shell / its key handler instead of booting |
| `0x1890`, `0x1ba8`, `0x07d8`, `0x0cb8` | `mov w0, #-1; ret` | **NAND erase and program return an error without touching the chip** |
| `0x9d84`, `0x9f9c` | → stub (not with `--boot`) | Stop just before the jump to ATF / to the kernel |

### Bootloader routines the stub calls

Addresses are offsets in the bootloader, base `0x10000000`.

| Offset | Routine |
|---|---|
| `0x1234` | Pin setup (table at `0x25270`) |
| `0x13ac` | NAND controller init |
| `0x13d8` | READ ID |
| `0x16a8` | NAND configuration (parameter block at `0x214c0`) |
| `0x1aec` | Read pages: (page, count, data buffer, spare buffer) |
| `0x4374`, `0x659c`, `0x7250` | DRAM client setup, clock frequency tables, delay calibration |
| `0x47e4` | Complete clock setup |
| `0xa030` | `main` |
| `0x1890`, `0x1ba8` | **Erase and program. Never call these.** |

## Stages

| Stage | What it does | Exit code when it finishes | Status |
|---|---|---|---|
| 1 | Pin setup, NAND init, READ ID (5 and 4 bytes) | 1 | Works |
| 4 | DRAM client setup, clock tables, delay calibration, then stage 3 | 3 | Works, on both cameras |
| 5 | Complete clock setup, then stage 3 | 3 | Never tried |
| 3 | Pin setup, NAND init and configuration, read `count` pages from `first` | 3 | On its own it fails: without the clock tables the page read never finishes |
| 2 | The bootloader's `main()` with the console captured | 2, or a hook code | Runs, but the ROM hung afterwards; see below |
| 6 | Jump to the bootloader's entry (boot from RAM) | does not return | Useless as a test: a healthy camera does not boot this way |

Exit codes (word at `STATE+0x08`):

| Code | Meaning |
|---|---|
| 1, 2, 3 | Stage finished |
| `0x21`, `0x22`, `0x23` | Timeout in one of the three bounded waits (NAND interrupt, the other interrupt flag, command status) |
| `0x41`, `0x42` | Bootloader reached its shell / key path |
| `0x50` | Stopped before the jump to ATF (the target is stored at `STATE+0x58`) |
| `0x51` | Stopped before the jump to the kernel |
| `0xe0` | Exception; vector number, ESR, ELR, FAR, SPSR are in the state block |
| `0x99` | Unknown stage number |

`st.py` prints the state block in readable form.

## A complete run

Preparation and invocation are in the [tools/stub README](../tools/stub/README.md). The log of a good
run looks like this (working camera, mode `boot`):

```
01:18:42 unplugged, waiting for reconnect
01:19:14 connected
ec170034: 400f841e
ads: 45 writes done
w 10000000 <- 12345678
10000000: 12345678
load: 152376 bytes at 10000000
load: 4096 bytes at 10900000
01:19:39 nand read, stage 4
...
jump 10900000: sent
dump: 784 bytes from 109f8000
stage 4  exit code 0x3  progress 1279  log bytes 0
...
nand config ret 0, next page 1280
dump: 1280 bytes from 11900000
dump: 163840 bytes from 11800000
dump: 2621440 bytes from 11000000
01:25:16 nand dump done
page status counts: {0: 1280}
```

`page status counts: {0: 1280}` means all 1280 pages were read without an error.

## Reading the NAND ID only

`run_cam.sh` does not use stage 1. By hand, after DRAM init and both uploads:

```sh
A=../bootrom-usb/amba_exec
$A w 0x109f8000 1 w 0x109f8004 0 jump 0x10900000
sleep 5
$A dump 0x109f8000 0x310 st1.bin
python3 st.py st1.bin
```

```
stage 1  exit code 0x1  progress 4  log bytes 0
read-id(5): ret 0  bytes 98 da 90 15 76 00 00 00
read-id(4): ret 0  bytes 98 da 90 15 00 00 00 00
```

The output is from the project's saved state file. The wait of five seconds is a guess for this
write-up; the stage is short.

## Pitfalls

- **Clock tables first.** Without the calls to `0x659c` and `0x7250` (stage 4 makes them) a page read
  never completes. Stage 3 alone ended with exit code `0x22`.
- **Stage 2 and the timer.** After the bootloader's `main()` had run, the ROM answered one read and
  then went silent. Cause: the bootloader stops a timer (`0xec170258 = 1`) that the ROM's delay loop
  waits on. The stub now saves and restores that word. **This fix has not been tested.**
- **Silence while the stub runs.** No USB requests between `jump` and the end of the stage.
  `run_cam.sh` sleeps 30 s for the page read and retries the first read-back once after another 40 s.
- **Reload the bootloader copy between stages.** The bootloader changes its own data while it runs;
  the script loads a fresh copy before a further stage.
- **A hung ROM** is cured only by unplugging and re-entering the USB mode.
- **"Enter ATF" is not a boot test.** With the stale load map the bootloader still reached the jump to
  ATF, because it reads whatever the map says. And a boot from RAM does not bring up even a healthy
  camera.

## After the dump

```sh
python3 tools/service-elf/bootarea_split.py OUT/data.bin OUT/parts
python3 tools/service-elf/pload.py show OUT/parts/userptb.bin
```

Dumps contain the vendor's code and your camera's data. Do not publish them.

## Safety rules

- Reading a working camera this way is acceptable; anything else on a working camera is not.
- Never call the erase (`0x1890`) and program (`0x1ba8`) routines, and do not remove their patches.
- With a working camera attached in USB mode, keep AmbaUSB closed, or at least keep your hands off its
  download button.
