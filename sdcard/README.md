# SD-card scripts

Česky: [README.cs.md](README.cs.md)

The camera's RTOS runs a file called `autoexec.ash` from the root of the microSD card at every boot.
That is the only access to a running camera this project needed: no serial console, no opened case.
The commands and their pitfalls are described in
[docs/sd-card-scripting.md](../docs/sd-card-scripting.md).

| Directory | What it does | Changes on the camera | Status |
|---|---|---|---|
| [`webcam/`](webcam/) | Turns the camera into a USB webcam (UVC, H.264) | RAM only; the "USB mode" setting is set to UVC by a firmware command | Verified on one unit, macOS host |
| [`ip-camera/`](ip-camera/) | Joins your WiFi network as a client; the firmware's RTSP server gives the stream. Keeps the camera from switching off and reloads the WiFi chip after a crash | RAM only (two words of the auto power-off timer); the WiFi name and password stay on the card | Verified on one unit for 3.5 hours; the WiFi chip crashes now and then, the published recovery was tested with simulated failures only |
| [`backup/`](backup/) | Copies all Linux-visible flash partitions of a working camera to the card | None (reads flash, writes the card) | The copy script is verified; the start-up timing was reworked and not re-run |
| [`device-info/`](device-info/) | Saves the device tree and a few system facts to the card | None | As above |

## How to use any of them

1. Copy the files of one directory (not the README) to the root of a FAT-formatted microSD card.
2. Insert the card, connect the camera to USB power or a computer, switch it on.
3. To undo: delete `autoexec.ash` from the card in a card reader.

All addresses and message numbers in these scripts are for firmware **V0.2.5 (2023.04.21)** of the
Dual Screen model. On any other firmware the `writel` lines write to unrelated memory. Check the
version in the camera's menu first.

## Rules

- `sleep` counts **milliseconds**.
- Never use `t drv nand ...` commands in a script or on a console. They operate on the flash.
- Do not save large memory blocks (`savebin`, `saveimage`) right at the start of a script. Scripts
  that did so made a working camera hang and had to be deleted from the card.
- Nothing in this directory writes to flash. Keep it that way on a camera you care about.
