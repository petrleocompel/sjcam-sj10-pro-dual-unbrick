# Boot-ROM USB tools

Česky: [README.cs.md](README.cs.md)

Small libusb programs that talk to the Ambarella H22 boot ROM when the camera is in its USB mode
(`4255:0010`, product name "H2"). The protocol is described in
[docs/boot-rom-usb-mode.md](../../docs/boot-rom-usb-mode.md).

**Every program here talks to the camera.** Close AmbaUSB and anything else that may open USB devices
before you run one. In this project the ROM stopped answering as soon as a second program touched the
device, and the only way back was to unplug and re-enter the USB mode.

## Build

```sh
brew install libusb      # once
make                     # builds all five tools
```

The Makefile assumes libusb from Homebrew on Apple Silicon macOS (`/opt/homebrew`). That is the only
setup these tools were built and used on. Elsewhere:

```sh
make LIBUSB_PREFIX=/usr/local                                   # Intel Mac with Homebrew
make LIBUSB_CFLAGS="$(pkg-config --cflags libusb-1.0)" LIBUSB_LIBS="$(pkg-config --libs libusb-1.0)"
```

Linux should work with the second form but was never tried.

## Files

| File | What it does | Effect on the camera |
|---|---|---|
| `amba_alive.c` | Sends two standard USB requests (get device descriptor, get status) to see whether the device still answers at all. | Read-only |
| `amba_rd.c` | `amba_rd ADDR...` reads one 32-bit word per address through the ROM. | Read-only |
| `amba_iomux_rd.c` | Dumps the pin-mux and GPIO registers. | Read-only |
| `amba_exec.c` | General tool: replay a DRAM init script, read and write words, load a file into RAM, dump RAM to a file, jump to an address. | **Changes RAM and registers, runs code.** Does not touch flash by itself. |
| `amba_nandid.c` | Reads the strap register and NAND controller registers, sets up the NAND pins and issues NAND RESET and READ ID by writing controller registers directly. | **Writes peripheral registers.** No flash contents are written. See the note below. |

### amba_exec

Commands are processed in the order given, several per call:

```
ads FILE            replay a DRAM init script (lines: write A,V / usleep N / poll A,MASK,VALUE)
r ADDR [N]          read N 32-bit words
w ADDR VAL          write one 32-bit word
load ADDR FILE      write a binary file to memory, word by word
dump ADDR LEN FILE  read memory into a file, word by word
jump ADDR           start execution at ADDR
sleep MS
```

Example (what `tools/stub/run_cam.sh` does first): check that the ROM answers, initialise DRAM with
the script from the vendor tool, and prove that RAM works.

```sh
./amba_exec r 0xec170034 1
./amba_exec ads /path/to/h22_lpddr3_456MHz.ads w 0x10000000 0x12345678 r 0x10000000 1
```

`load` and `dump` move one word per USB control transfer. DRAM init plus uploading the 152 kB
bootloader copy and the stub took about 20 s, downloading 2.5 MB about five and a half minutes.

`w`, `load` and `jump` can do anything the SoC can do, including driving the NAND controller. The tool
has no safety net. Read the safety rules below before pointing it at registers or code you have not
checked.

### amba_nandid: did not deliver the NAND ID

The strap and register reads at the start of `amba_nandid` are useful (the strap register
`0xec170034` read `0x400f841e` on both cameras). The READ ID sequence at the end returned
`00 00 00 00 00` in every recorded run: poking the controller registers from the host was not enough.
The NAND ID was finally read by running the bootloader's own routine through the stub
([tools/stub](../stub/), stage 1). The file is kept because the register sequence documents what was
tried.

## Safety rules

- A working camera is for reading only. Use `amba_alive`, `amba_rd`, `amba_iomux_rd` on it, and
  `amba_exec` only with the unmodified scripts in `tools/stub` (which never write flash).
- Never call the bootloader's erase (`0x1890`) or program (`0x1ba8`) routines, from the stub or by
  hand with `jump`. (Offsets in the V0.2.5 bootloader, loaded at `0x10000000`.)
- Do not send USB requests while code you started with `jump` is still running.
- When the ROM stops answering, unplug the camera and enter the USB mode again. Nothing else helped.
