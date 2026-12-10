# Unbricking through the boot-ROM USB mode

Česky: [unbricking.cs.md](unbricking.cs.md)

How one SJ10 Pro Dual Screen that no longer booted was brought back with the vendor's AmbaUSB tool and
a rebuilt service file. **Verified on exactly one camera.** Read the whole page before you start; the
flashing step erases everything in the camera's flash.

> **Risk.** AmbaUSB's programmer erases the whole NAND (except bad blocks) before it writes. The
> unit's calibration, its settings and whatever firmware was there are gone afterwards, whether or not
> the camera boots. Do this only to a camera that is already dead, never to a working one.

## What happened

The camera stopped booting after an SD-card firmware update, "probably with the wrong file". Which
file it was and which version the camera had before is not known. **The original cause of the brick
was never established.** Flash and hardware turned out to be fine.

| Attempt | Service file | Result |
|---|---|---|
| 1 | Ready-made "pseudo N" ELF from a service package | Flashed. Did not boot. It also replaced the original BST and BLD with first-generation ones, a new problem on top of the old one |
| 2 | "B": BLD from the working camera + V0.2.5 images + NAND parameters for the Kioxia chip | Every partition verified OK. Did not boot |
| 3 | "C": B + the working camera's BST and PBA | Every partition verified OK. Did not boot |
| 4 | "D": C + corrected load map | Every partition verified OK. **Booted** |

In the course of these attempts the boot area of both cameras was read back over USB and compared
([reading-nand-over-usb.md](reading-nand-over-usb.md)). Flash content matched what had been written,
byte for byte, and the bootloader, run from RAM, read everything and got as far as "Enter ATF". The
difference was in 15 words of the user partition table.

### The PloadInfo pitfall

The service ELF contains a small programmer that AmbaUSB runs on the camera. The programmer writes the
images, and it also writes the partition tables. Into the user partition table it puts a **load map**
(PloadInfo: where the read-only and read-write parts of the system end up in RAM, how long they are).
It does not take that map from the `sys` image you gave it. It takes it from constants compiled into
the programmer, and those belong to the system that originally came inside the ELF.

Replace the `sys` image with a newer one and the map is stale. The bootloader then copies the system
to RAM shifted and incomplete. Nothing can run, and yet:

- AmbaUSB reports success and "Program OK" for every partition, because every image really is in
  flash, intact;
- the bootloader reads everything the map tells it to and proceeds to "Enter ATF" without an error.

The fix is to patch the constants in the programmer (`build_elf.py --pload`). The numbers are in
[boot-chain-and-nand.md](boot-chain-and-nand.md#the-load-map-ploadinfo).

Whether B would have booted with only the load map corrected (that is, with the service package's own
BST and PBA) was not tested. The BST of the working camera differs from the package's in eight words of
DDR settings, so D uses the working camera's.

## What you need

| Item | Notes |
|---|---|
| A computer with AmbaUSB | Version 4.0.8 for macOS was used. It is Ambarella's tool and is not included; obtain it yourself |
| The base service ELF | `SJ10Pro_V0.1.0N_20220423.elf`; see [building-the-service-elf.md](building-the-service-elf.md) |
| The V0.2.5 update file | `SJ10PRO_Dual_FWUPDATE.bin` from the vendor's firmware download |
| BLD, BST and PBA from a working camera of the same variant | Read with `tools/stub/run_cam.sh`; this is the part you cannot download |
| A bent paper clip | [boot-rom-usb-mode.md](boot-rom-usb-mode.md) |

If you have no working twin, you have no known-good BST for your board. The procedure as verified here
depends on one.

## Procedure

### 1. Make sure it is the same hardware

Read the NAND ID of the dead camera (stub stage 1). It must be `98 DA 90 15 76`. A 128 MB chip means a
CT/RTL camera, and nothing here applies. See [hardware.md](hardware.md).

### 2. Build the service file

Follow [building-the-service-elf.md](building-the-service-elf.md). Before going on, check its output:

- every image is listed with `OK`;
- there is a line `programmer: PloadInfo rewritten, 15 words ...`;
- `0x15e5780` (end of system) minus `0x20000` equals the `sys` length shown, `0x15c5780`.

### 3. Set up AmbaUSB

- Chip: `S5L(H2S/H22)`.
- Board configuration: `H22.LPDDR3.NAND`.
- Firmware: your service ELF.
- **Verify: on.** Without it you get no per-partition result.
- Message level 4, to get a useful log: `MsgLevel=4` in the `[General]` section of
  `~/.config/Ambarella/ambausb.conf`.

Use an unmodified installation of AmbaUSB.

### 4. Close everything else

Close every program that may touch USB devices (here: Wattson, Helium, adb). If another program
accesses the camera, the boot ROM stops answering and the session is lost.

### 5. Start AmbaUSB with a log

From a terminal, so that the tool's messages are kept
([tools/macos](../tools/macos/) has `guard.sh`):

```sh
(/bin/sleep 4; tools/macos/guard.sh >> "$LOGDIR/guard.log" 2>&1) &
exec script -q "$LOGDIR/ambausb-run.log" /Applications/AmbaUSB.app/Contents/MacOS/AmbaUSB
```

### 6. Connect the camera in boot-ROM USB mode and download

Battery out, contacts shorted, plug in, release ([details](boot-rom-usb-mode.md)). AmbaUSB shows the
device. Click the download (arrow) button once and do not touch anything until it is finished.

What the log showed in the successful run:

| Time | Event |
|---|---|
| 0 s | Device `4255:0010` found ("USB Mode") |
| +15 s | Download started: DRAM init script, then AmbaUSB's own bootloader is uploaded and started |
| +29 s | Camera re-enumerates as "Ambarella USB generic class" ("Amboot Mode"); service ELF upload starts |
| +37 s | `Firmware (50489376 bytes) is transfered!`, camera disconnects and programs the flash |
| +57 s | Camera re-enumerates and reports the result |

### 7. Read the result

"Success" in the window only means the upload worked. The outcome of programming is in the log:

```
Partition bst: Program OK
Partition bld: Program OK
Partition spl: Program OK
Partition sec: Program OK
Partition bak: Program OK
Partition rmd: Program OK
Partition rom: Program OK
Partition dsp: Program OK
```

All eight listed partitions must say `Program OK`. These lines only appear with Verify switched on.

### 8. Boot

Quit AmbaUSB, unplug the camera, then power it normally without an SD card. The revived camera came up
on USB power alone, without battery and without card, and appeared on the computer as a mass-storage
device (`070a:4026` "A9 Platform") roughly a quarter of a minute after it was plugged in again.

## After a successful flash

- The camera runs with default settings. Its calibration data is gone; the effect on image quality was
  not assessed.
- At the time of writing these were **not yet checked** on the revived unit: WiFi, recording, both
  displays, the version shown in the menu. The webcam tests that followed the revival
  ([usb-webcam.md](usb-webcam.md)) were, as far as the project record shows, done on this unit.

## If it still does not boot

1. Read the boot area and both partition tables back
   (`tools/stub/run_cam.sh OUT`), split the dump (`bootarea_split.py`) and compare:
   `pload.py diff OUT/parts/userptb.bin pload_new.bin` must say `identical`, and BST, BLD and PBA must
   have the CRCs you put in.
2. If all of that matches, what remains is: a different hardware variant, the missing calibration (it
   could be copied from a working camera's `mtd8`/`mtd9` backup; **not tried**), or a hardware fault.
3. The next step would be to find out how far a boot from flash gets, for example on the UART or with
   a bootloader that can report over USB. The project did not need to go there.

Do not use the stub's "boot from RAM" mode as a test of whether the camera would boot: a healthy
camera does not start that way either.

A red LED blinking once per second is probably the charger chip complaining about the missing battery
and says nothing about the firmware ([hardware.md](hardware.md#loose-ends)).

## Rules that were followed throughout

- The working camera is for reading only: no AmbaUSB download, no `t drv nand ...` on its console.
- While the working camera is attached in USB mode, the download button in AmbaUSB is not touched.
- Flashing the broken camera happens only as a deliberate, agreed step, never as a side effect of a
  script.
- The bootloader's erase and program routines are never called from the stub.
