# The boot-ROM USB mode

Česky: [boot-rom-usb-mode.cs.md](boot-rom-usb-mode.cs.md)

The Ambarella H22 has a boot ROM that can talk USB instead of booting from flash. It works on a camera
whose flash content is destroyed, which makes it the way back from a brick. It also works on a healthy
camera and changes nothing there as long as you only read.

## Entering the mode

1. Remove the battery.
2. Look into the battery compartment. Near the outer edge of the camera there are two small holes
   next to each other. At the bottom of each hole is a contact; above it sits the edge of a metal
   plate.
3. Bend a paper clip into a U so that its two ends fit into the two holes. Insert it and tilt it
   towards yourself so that the ends touch the two contacts **without touching the metal plate**.
4. While holding the contacts shorted, plug in the USB cable to the computer.
5. When the computer sees the device, release the clip. Leave the cable plugged in.

`tools/macos/usb-monitor.sh` announces the moment the device appears.

The camera enumerates as:

```
VID:PID       4255:0010
Manufacturer  Amba
Product       H2
Serial        123456789ABC      (a fixed string, not the camera's serial number)
Endpoints     0x01 bulk OUT, 0x81 bulk IN, high speed
```

To leave the mode, unplug the cable.

Photos of the contacts exist in owner communities; none are included here because their origin and
licence are unknown.

## The protocol

The ROM implements two vendor requests on the control endpoint. All values are little-endian.

| Operation | bmRequestType | bRequest | wValue | wIndex | Data |
|---|---|---|---|---|---|
| Read a 32-bit word | `0xC0` (vendor, IN) | 0 | address bits 31–16 | address bits 15–0 | 4 bytes returned |
| Command | `0x40` (vendor, OUT) | 0 | 0 | 0 | 12 bytes: `command`, `address`, `data` |

Commands:

| `command` | Meaning |
|---|---|
| `0x30000000` | Write `data` to `address` |
| `0x00010000` | Call the code at `address`. The ROM uses `blr`, so the code can return to the ROM and the USB connection survives |

That is all the tools in this repository use. A read, a write and a call are enough to initialise
DRAM, load code and run it. `tools/bootrom-usb/amba_exec.c` is a complete client in under 80 lines.
The vendor's AmbaUSB additionally sends bulk data (it uploads its own bootloader that way); that part
of the protocol was not examined.

What the ROM does with other requests was probed briefly and is not documented here.

## State of the machine in this mode

- The CPU runs the ROM in AArch64 at EL3.
- DRAM is **not** initialised. Before RAM can be used, the DDR controller has to be set up with the
  register sequence in the vendor tool's `h22_lpddr3_456MHz.ads` (45 register writes plus waits).
  `amba_exec ads FILE` replays it. A quick check that it worked: write a word to `0x10000000` and read
  it back.
- The NAND controller is not set up. The ROM offers no flash access.
- The strap register is at `0xec170034` (`0x400f841e` on this camera).
- The ROM's own delay loop depends on a timer controlled by `0xec170258`. Code that stops this timer
  and then returns leaves the ROM hanging in its next delay.

## Pitfalls

- **Only one program may touch the device.** When another program opened or queried it, the ROM
  stopped answering the vendor requests. Standard requests such as GET_STATUS still worked, so the
  device looked alive. Programs that had to be closed here: Wattson, Helium and `adb`. Close
  everything that enumerates or polls USB devices. `tools/macos/guard.sh` watches for
  intruders while AmbaUSB runs.
- **A silent ROM stays silent.** The only thing that helped was to unplug, short the contacts again
  and plug in.
- **Do not talk while your code runs.** After a `jump`, send nothing until the code has returned. The
  scripts wait a fixed time instead of polling.
- **Word-at-a-time transfers are slow.** Reading the first 2.5 MB of flash out of RAM takes five to
  six minutes.

## What comes after: AmbaUSB's bootloader

When AmbaUSB flashes, it first initialises DRAM, uploads a bootloader of its own into RAM and starts
it. The camera then drops off the bus and comes back as `4255:0001` "Ambarella USB generic class".
From there the tool uploads the service ELF, which contains the programmer and the images. See
[unbricking.md](unbricking.md).

## Safety

Reading is harmless. Writing registers and running code is not: the same three primitives can drive
the NAND controller.

- Use a working camera for reading only.
- With a working camera attached in this mode, do not click the download (arrow) button in AmbaUSB.
  The programmer erases the whole flash before it writes.
- Never call the bootloader's erase and program routines (`0x1890` and `0x1ba8` in the V0.2.5
  bootloader loaded at `0x10000000`).
