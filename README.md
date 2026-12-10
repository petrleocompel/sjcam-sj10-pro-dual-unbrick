# sj10pro-toolkit

Notes, scripts and tools from reverse-engineering the **SJCAM SJ10 Pro Dual Screen** action camera
(Ambarella H22). Three things came out of it:

1. **A dead camera was brought back** through the SoC's boot-ROM USB mode, using the vendor's AmbaUSB
   tool and a rebuilt service file. The decisive finding: the service file's built-in programmer writes
   a compiled-in load map for the system image into the partition table. If that map does not match
   the system you flash, the camera stays dead although every partition verifies OK.
2. **The camera works as a USB webcam** (1080p, H.264) with a script on the SD card, without opening
   it and without changing its flash.

3. **The camera works as a WiFi IP camera** (RTSP, 720p), powered from USB without a battery, again
   with a script on the SD card. The script holds back the auto power-off timer and reloads the
   WiFi chip when its firmware crashes, which it does now and then.

Česká verze: [README.cs.md](README.cs.md). Every page has a Czech translation next to it
(`*.cs.md`); the English pages are the primary ones.

> ## ⚠️ Read this first
>
> - **You can destroy a camera with this.** Flashing through AmbaUSB erases the entire flash before
>   writing, including the unit's calibration. Do it only to a camera that is already dead.
> - **Everything here is specific to firmware V0.2.5 (2023.04.21) on the hardware variant with the
>   256 MB Kioxia/Toshiba NAND (ID `98 DA 90 15 76`).** The scripts contain raw memory addresses. On
>   another firmware version or on the CT/RTL variant they write to the wrong places.
> - **Each result was obtained on one or two cameras.** "Verified" below means "worked on the unit we
>   had", nothing more.
> - No warranty of any kind. You act at your own risk.

## Status

| Topic | State | Details |
|---|---|---|
| Entering the boot-ROM USB mode, reading memory through the ROM | Verified on two units | [docs/boot-rom-usb-mode.md](docs/boot-rom-usb-mode.md) |
| Reading the first 2.5 MB of flash over USB (NAND ID over USB: one unit) | Verified on two units | [docs/reading-nand-over-usb.md](docs/reading-nand-over-usb.md) |
| Rebuilding the service ELF (reproducible, same bytes as the file that was flashed) | Verified | [docs/building-the-service-elf.md](docs/building-the-service-elf.md) |
| Unbricking with AmbaUSB and the rebuilt ELF | Verified on one unit | [docs/unbricking.md](docs/unbricking.md) |
| USB webcam, 848×480, 1280×720 and 1920×1080 at 30 fps, macOS host | Verified on one unit | [docs/usb-webcam.md](docs/usb-webcam.md) |
| USB webcam at 3840×2160 | Inconsistent (worked once, failed once) | |
| USB webcam on Windows or Linux hosts | Untested | |
| Backup of a working camera to the SD card | The copy script is verified; the published start-up timing is untested | [sdcard/backup](sdcard/backup/) |
| Revived camera: WiFi, recording, both displays, menu | Not yet checked at the time of writing | |
| Restoring calibration from another unit | Untested | |
| Stub stage 5, and the timer fix for stage 2 | Untested | [tools/stub](tools/stub/) |
| WiFi IP camera (RTSP), 5 GHz, 30 fps, USB power without battery | Verified on one unit, runs of up to 3.5 hours | [docs/ip-camera.md](docs/ip-camera.md) |
| Auto power-off held back by the script | Verified on one unit | [docs/ip-camera.md](docs/ip-camera.md#auto-power-off-without-a-battery) |
| Recovery after a crash of the WiFi chip's firmware | Two real crashes survived with an earlier form of the script; the published form tested with simulated failures only | [docs/ip-camera.md](docs/ip-camera.md#the-wifi-chips-firmware-crashes) |
| Cause of the WiFi chip crashes | Unknown | |
| IP camera for a day or more | Untested | |
| Any CT/RTL camera, any other firmware version | Untested | [docs/hardware.md](docs/hardware.md) |
| Original cause of the brick | Unknown | |

## Documentation

| Page | Content |
|---|---|
| [docs/hardware.md](docs/hardware.md) | The camera, its chips, USB identities, hardware variants and how to tell them apart |
| [docs/boot-chain-and-nand.md](docs/boot-chain-and-nand.md) | Boot stages, NAND layout, partition tables, the load map, firmware file formats |
| [docs/boot-rom-usb-mode.md](docs/boot-rom-usb-mode.md) | Entering the USB mode, the ROM's protocol, pitfalls |
| [docs/reading-nand-over-usb.md](docs/reading-nand-over-usb.md) | The stub that runs the camera's own bootloader routines to read flash |
| [docs/building-the-service-elf.md](docs/building-the-service-elf.md) | `build_elf.py`: inputs, command, expected output, checks |
| [docs/unbricking.md](docs/unbricking.md) | The repair, step by step, including the load-map pitfall |
| [docs/sd-card-scripting.md](docs/sd-card-scripting.md) | `autoexec.ash`: commands, timing, Linux access, getting the RTOS log |
| [docs/usb-webcam.md](docs/usb-webcam.md) | The webcam mode and why each line of the script is needed |
| [docs/firmware-analysis.md](docs/firmware-analysis.md) | Image formats, architecture, method, address tables |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Troubleshooting and FAQ |
| [docs/ip-camera.md](docs/ip-camera.md) | WiFi client mode and RTSP: how it works, auto power-off, WiFi chip crashes and recovery, measurements, security |

## Repository layout

| Path | Content | Touches a camera? |
|---|---|---|
| [`sdcard/webcam/`](sdcard/webcam/) | SD-card script for the webcam mode | Runs on the camera; RAM only |
| [`sdcard/ip-camera/`](sdcard/ip-camera/) | SD-card scripts for the WiFi IP camera | Runs on the camera; RAM only |
| [`sdcard/backup/`](sdcard/backup/), [`sdcard/device-info/`](sdcard/device-info/) | SD-card scripts that copy flash partitions and system facts to the card | Runs on the camera; read-only |
| [`tools/bootrom-usb/`](tools/bootrom-usb/) | libusb tools for the boot-ROM USB mode | Yes. Three are read-only, two can write registers and run code |
| [`tools/stub/`](tools/stub/) | Stub, bootloader patcher and the script that reads NAND over USB | Yes. Reads flash, writes RAM |
| [`tools/service-elf/`](tools/service-elf/) | Building and checking the service ELF, firmware file helpers | No (files only) |
| [`tools/analysis/`](tools/analysis/) | Disassembly and cross-reference helpers, RTOS log decoder | No (files only) |
| [`tools/webcam/`](tools/webcam/) | Script generator, descriptor dump, frame-count test | Generator: no. Test tools: read-only / open a video stream |
| [`tools/ipcam/`](tools/ipcam/) | Network helpers for the IP camera: telnet commands, finding and watching the camera, replacing the script on a running camera | Yes, over the network; `push_script.sh` overwrites a file on the card |
| [`tools/macos/`](tools/macos/) | USB watchers for macOS | No (read the I/O registry) |

Each directory has its own README with build commands and a per-file description.

## Quick start: webcam

1. Check that the camera runs firmware V0.2.5 (2023.04.21).
2. Copy [`sdcard/webcam/autoexec.ash`](sdcard/webcam/autoexec.ash) to the root of the microSD card.
3. Insert the card, connect the camera to the computer, switch it on, wait about 20 seconds.
4. Select the camera "Amba Video Class H264" in your application.

To undo, delete the file from the card (in a card reader; the camera does not show the card in webcam
mode).

## Quick start: IP camera

1. Check that the camera runs firmware V0.2.5 (2023.04.21).
2. Copy `autoexec.ash` and `ipcam.sh` from [`sdcard/ip-camera/`](sdcard/ip-camera/) to the root of
   the microSD card, and `ipcam.conf.example` as `ipcam.conf` with your network name and password.
3. Insert the card, connect USB power, switch the camera on, wait half a minute.
4. Open `rtsp://<camera address>/live`.

Read the [security notes](docs/ip-camera.md#security) first: the firmware has a telnet root login
without a password, a web server that shows the SD card, and no password on the stream.

## Safety rules

These were followed throughout the project and are repeated next to every tool they concern.

- A working camera is for **reading only**: no AmbaUSB download, no `t drv nand ...` commands.
- While a working camera is attached in boot-ROM USB mode, do not touch AmbaUSB's download button.
- Flash only the broken unit, and only as a deliberate step.
- Never call the bootloader's erase and program routines from the stub.
- Do not put scripts on the SD card that save large memory blocks at start-up; they hung a working
  camera.
- Close every other program that talks to USB devices before using the boot-ROM USB mode.

## What is not in this repository

No vendor firmware, no service ELFs, no AmbaUSB, no dumps from cameras, no disassembly listings. The
documentation says what each needed file is, where its owner gets it, and how to check that it is the
right one (sizes, CRC-32 and SHA-256 values). `.gitignore` is set up to keep such files out; keep your
working files in `./work/`, which is ignored.

Requirements for the tools: Python 3, clang, libusb (`brew install libusb`), and for the flashing
itself Ambarella's AmbaUSB (4.0.8 was used). Everything was developed and used on macOS.

## License

The original scripts, tools and documentation in this repository are offered under the
[MIT License](LICENSE).

*Note for the repository owner: MIT is a suggestion made when the repository was assembled. Change
the license and the copyright line in `LICENSE` as you see fit before publishing, then delete this
note.*

The license covers only what is in the repository. SJCAM's firmware, Ambarella's tools and any data
read from a camera are neither included nor covered, and remain subject to their owners' terms.

This project is not affiliated with SJCAM or Ambarella.
