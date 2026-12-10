# Firmware analysis notes

Česky: [firmware-analysis.cs.md](firmware-analysis.cs.md)

How the firmware images were taken apart and which addresses were found. The helper scripts are in
[tools/analysis](../tools/analysis/). No firmware and no long listings are in this repository; you
work on your own copy of the vendor's files.

All addresses on this page are for firmware **V0.2.5 (2023.04.21)** of the Dual Screen model.

## The images

Split the vendor's update file:

```sh
python3 tools/service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/
```

| Image | What it is | Architecture | Load address |
|---|---|---|---|
| `sys.bin` | The RTOS and the whole camera application | ARM32 (A32 instructions) | `0x20000` |
| `dsp.bin` | DSP code | – | – |
| `rom.bin` | Data for the RTOS side; flashed to the SYS_DATA partition. Not examined | – | – |
| `lnx.bin` | Linux kernel 4.9.0 | AArch64 | `0x3a680000` |
| `rfs.bin` | Linux root file system, squashfs 4.0 with LZO compression | – | – |
| bootloader (`bld.bin`, from a NAND dump) | Ambarella bootloader | AArch64 | `0x10000000` |
| boot ROM (dumped over USB) | – | AArch64 | `0xffff0000` |

The cores are 64-bit, and bootloader, ATF and Linux use them that way. The RTOS image is 32-bit ARM
code all the same. If a disassembly of `sys.bin` looks like noise, the wrong architecture is selected.

`sys.bin` is the image body without its 256-byte header, so file offset = address − `0x20000`.

The root file system unpacks with the usual squashfs tools. It is BusyBox-based and contains, among
other things, `AmbaRTSPServer`.

## Working method

The scripts are deliberately primitive: no project files, no database, just "show me this range" and
"who refers to this". They need only Python and the clang/objdump that come with Apple's command line
tools.

1. **Start from a string.** Log messages and command names are in the image as plain text.

   ```sh
   strings -t x fw/sys.bin | grep -i uvc
   python3 tools/analysis/xref32.py fw/sys.bin 0x20000 "rec_connected_cam_usb_connect"
   ```

   `xref32.py` reports every place that builds the string's address with a `movw`/`movt` pair or holds
   it as a literal word:

   ```
   {'0x4d2ef0': 'rec_connected_cam_usb_connect'}
   movw  @0x38590 -> 0x4d2ef0 'rec_connected_cam_usb_connect'
   ```

   A string argument must match from the first character of the string in the image, otherwise the
   address found is in the middle of it and nothing refers to it.

2. **Disassemble around the hit.**

   ```sh
   tools/analysis/dis32.sh fw/sys.bin 0x20000 0x38514 0x38700 > f74.txt
   ```

3. **Annotate.** `strs.py` resolves the address pairs in a listing and shows the strings behind them,
   which usually tells what a function is about:

   ```sh
   python3 tools/analysis/strs.py fw/sys.bin f74.txt
   ```

   For the start of the UVC encoder routine this prints, for example:

   ```
   dc760 0x50bc6c '[UVCD] Host wants to Start encode!'
   dc7a8 0x50bd08 '[UVCD] H264 Format. '
   ```

4. **Follow data.** `xref32.py` also takes addresses: `xref32.py fw/sys.bin 0x20000 69f3fc` lists the
   code that touches the application's flag word. `blxref.py` lists the callers of a function, and
   `constxref.py` finds where a constant such as a message number is built:

   ```sh
   python3 tools/analysis/blxref.py fw/sys.bin 0x20000 89cd0       # who resets the idle counter?
   python3 tools/analysis/constxref.py fw/sys.bin 0x20000 E0010011 # who posts the power-off message?
   ```

5. **Confirm on the camera.** Read or change the word with `readl`/`writel` from an SD-card script,
   and save the RTOS log to see what the firmware said
   ([sd-card-scripting.md](sd-card-scripting.md)). On a camera that is on the network the same works
   live from the Linux side with `devmem`
   ([sd-card-scripting.md](sd-card-scripting.md#reaching-rtos-memory-from-linux)).

For AArch64 code (the bootloader) `xref.py` does the same job with ADRP/ADD pairs. The bootloader
itself was disassembled as a whole with clang and objdump in the same way `dis32.sh` does it for a
range; `dis.py` prints a range of such a listing in two columns.

## Addresses in the `sys` image (V0.2.5)

| Address | What |
|---|---|
| `0x82130` | State machine that handles a USB connection |
| `0x38514` | Message handler 74, `rec_connected_cam_usb_connect` |
| `0xdcda8` | Start of the UVC class |
| `0xdc750` | `AppUvcd_EncodeStart`; prints "Not support for MJPEG!" for the MJPEG format |
| `0x69f3fc` | GFlags of the camera application; handler 74 requires `(GFlags & 0x14) == 4` |
| `[[0x4051c68] + 0x7b]` | The "USB mode" setting (0 storage, 2 charge only, 3 UVC, 4 "simple") |
| `0x158b968` | High-speed UVC descriptor table (`0x25c` bytes) |
| `0x158be88` | Length of that table |
| `0x4011c4c` | RTOS log ring buffer (`0x40000` bytes) |
| `0x18dffa0` | Structure holding the log write position at offset `0x5e0` (the word at `0x18e0580`) |
| `0x89b5c` | Auto power-off: timer handler, once per second. Code words used as a firmware check: `0x89b68` = `0xE3500002`, `0x89b6c` = `0x089DA818` |
| `0x42544b0` | Auto power-off state: `+4` timer registered, `+8` mode (1 = 180 s, 2 = 300 s, 3 = 600 s, other = `0xffff` s), `+0xc` idle seconds |
| `0x89c30`, `0x89cd0` | Auto power-off: set mode (0 unregisters the timer), reset the counter |
| `0x34444` | Activity check called by the auto power-off handler |
| `0x422300`, `0x422394` | `AmpNetCtrl_WifiStop`, `AmpNetCtrl_WifiStart` |
| `0x8a6bc` | The application's WiFi stop (handler 205) |
| `0x3ba54` | WiFi tick; preference 182 = WiFi on/off; wanted state `[0x4254548]`, current state `[0x425454c]` |

Messages of the camera application:

| Message | Meaning |
|---|---|
| `0xF00103C8` | Sent after charger detection; leads to handler 222 |
| `0xF0010399` | "USB connected"; handler 74 |
| `0xF0FF0138` | Stop live view ("VfStop"); handler 92 |
| `0xF0FF013C` | WiFi stop; handler 205 |
| `0xF0FF013D` | Handler 206 (WiFi; not examined further) |
| `0xE0010011` | Power off; posted by the auto power-off timer, handled near `0x85f4c` |

The auto power-off and WiFi entries are explained in [ip-camera.md](ip-camera.md).

## Addresses in the bootloader (V0.2.5, base 0x10000000)

See the table in [reading-nand-over-usb.md](reading-nand-over-usb.md#bootloader-routines-the-stub-calls).
Bootloader length `0x25338`, CRC-32 `a3b3b543`.

## Strings that identify the hardware variant

| Firmware | WiFi | Panel |
|---|---|---|
| V0.2.5 (`Dual`) | `bcmdhd` | `ZH013X2555A`, `SJCAM9806E` |
| V0.3.1CT (`RTL`) | `8821cs` | `wdf9648w` |

The charger chip name `SGM41511` also appears as a string.

## What may be published

Addresses, offsets, message numbers, short excerpts and your own tools: yes. The vendor's images,
dumps from a camera and long disassembly listings: no. `.gitignore` in this repository is set up
accordingly.
