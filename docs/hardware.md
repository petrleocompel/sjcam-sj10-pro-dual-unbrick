# Hardware and variants

Česky: [hardware.cs.md](hardware.cs.md)

What is known about the camera this repository deals with, and how to tell whether yours is the same.
Everything in the first table was measured on two units; the variant information further down is
partly from firmware strings and partly hearsay and is marked as such.

## The camera this work was done on

| | |
|---|---|
| Model | SJCAM SJ10 Pro Dual Screen (firmware model string `SJ10ProDualSCR`) |
| SoC | Ambarella H22 (AmbaUSB lists it as `S5L(H2S/H22)`), ARM Cortex-A53 cores |
| RAM | LPDDR3 (the vendor tool's board configuration is `H22.LPDDR3.NAND`); the tool sets up 1024 MB and the Linux memory map ends at `0x40000000` |
| Flash | Toshiba/Kioxia TC58NVG1S3H SLC NAND, 256 MiB, page 2048 bytes, 128 spare bytes per page, 128 KiB erase blocks, 8-bit BCH ECC |
| NAND ID | `98 DA 90 15 76` |
| WiFi | Broadcom BCM4345 revision 9 on SDIO, 2.4 and 5 GHz (kernel module `bcmdhd` 100.10.545.16, chip firmware 7.45.96.123). Details and its crashes: [ip-camera.md](ip-camera.md) |
| Display panels (firmware strings) | `ZH013X2555A`, `SJCAM9806E` |
| Software | Ambarella dual-OS: an RTOS runs the camera, Linux 4.9.0 ("AmbaLink") runs next to it and holds the network programs (for example `AmbaRTSPServer`) |
| Firmware | V0.2.5 (2023.04.21) |

Two units were available: one working, one that no longer booted after an SD-card firmware update
"probably with the wrong file". Both have the same NAND chip and report the same strap register.

The battery of these units was dead. Both cameras run from USB power alone, with the battery removed.

### Strap register

In the boot-ROM USB mode the register `0xec170034` reads `0x400f841e` on both cameras. Decoded: boot
from NAND, BCH ECC, 2048-byte pages, spare area 16:1 (128 bytes), 4 KB of boot code.

### USB identities

| VID:PID | Name | When |
|---|---|---|
| `4255:0010` | "H2" (manufacturer "Amba") | Boot-ROM USB mode ([how to enter](boot-rom-usb-mode.md)) |
| `4255:0001` | "Ambarella USB generic class" | AmbaUSB's own bootloader running from RAM, during flashing |
| `070a:4026` | "A9 Platform" (vendor "AmbarellaInc") | Normal operation: mass storage (class 8) |
| `4255:00bf` | "Amba Video Class H264" | Webcam mode ([usb-webcam.md](usb-webcam.md)), class EF/02/01 |

### Memory map seen from Linux

From the kernel log of the working camera: RTOS region `0x00020000`–`0x3a000000`, shared memory
`0x3a000000`–`0x3a600000`, Linux gets the 90 MB above that. Linux boots with
`root=/dev/mtdblock5 rootfstype=squashfs console=ttyS1` and brings up three of the four cores.

## Variants

The model name does not identify the hardware. At least two families exist, and their firmware files
are not interchangeable:

| | "Dual" (this repository) | "CT" / "RTL" |
|---|---|---|
| Update file name | `SJ10PRO_Dual_FWUPDATE.bin` | `SJ10PRO_RTL_FWUPDATE.bin` |
| Firmware looked at | V0.2.5 | V0.3.1CT |
| WiFi | Broadcom (`bcmdhd`) | Realtek `8821cs` |
| Panel string | `ZH013X2555A` / `SJCAM9806E` | `wdf9648w` |
| NAND | 256 MB | 128 MB |

The CT column comes from reading the V0.3.1CT firmware file only; no CT camera was available. Owners
also report an "RTL" series with hardware revisions V1.2 and V1.4 that cannot be told apart reliably
from the outside. That is hearsay and was not checked.

Firmware packages collected for the project, by their names: R0.1.5, R0.1.9, R0.2.2
(all dated 2023-01-29), V0.2.4 (2022-12-20), V0.2.5 (2023-04-21) for the Dual family, and V0.2.7CT
(2023-08-30), V0.3.1CT (2023-12-15) for the CT family.

### How to tell what you have

- **Working camera:** the firmware version is in the menu. The Linux-side backup
  ([sdcard/backup](../sdcard/backup/)) records the NAND chip and its size in `dmesg.txt`.
- **Firmware file:** the name of the update file your camera accepts (`Dual` or `RTL`) tells the
  family.
- **Dead camera:** read the NAND ID in the boot-ROM USB mode with the stub, stage 1
  ([reading-nand-over-usb.md](reading-nand-over-usb.md)). `98 DA 90 15 76` is the 256 MB chip
  described here. The stub itself is built for the V0.2.5 bootloader, so on another variant even this
  step is an experiment.

**Everything in this repository (addresses, offsets, scripts, the service-file recipe) applies to
firmware V0.2.5 (2023.04.21) on the 256 MB Kioxia NAND variant.** Nothing here was tried on a CT/RTL
camera.

## Loose ends

- Red LED blinking at 1 Hz: the firmware contains the string `SGM41511`, a charger IC whose status
  output blinks at 1 Hz when charging is suspended, for example without a battery. If the LED is wired
  to that output, the blinking says nothing about whether the firmware runs. The wiring on the board
  was not verified.
- The camera's own serial numbers are not needed for anything here.
