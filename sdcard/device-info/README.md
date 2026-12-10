# Device information

Česky: [README.cs.md](README.cs.md)

Collects a few facts about a running camera onto the SD card. Read-only for the camera. Use it like
the backup script: copy `autoexec.ash` and `info.sh` to the card root, boot, wait a minute, read the
card. The result is in `info/`:

| File | Content |
|---|---|
| `fdt.dtb` | The device tree the kernel was booted with |
| `log.txt` | `/proc/iomem`, the kernel command line from the device tree, the NAND node of the device tree, `/proc/ambarella`, and a few words of the bootloader read from RAM with `devmem` |
| `DONE.txt` | Written last |

`info.sh` is the project's second-round script (renamed, logic unchanged). As with the backup, the
`autoexec.ash` here uses reworked timing and has not been run in this exact form.

The original start-up script also saved two memory areas directly from the RTOS:

```
savebin c:\bld_ram.bin 0x10000000 l 0x100000
...
savebin c:\atf_ram.bin 0x4000 l 0x8000
```

The first one worked at least once and produced a 1 MB image of the RAM where the bootloader sits.
Both lines are left out here, because scripts that save large memory blocks at start-up were later
found to hang the working camera. If you need such a dump, put the `savebin` well after boot,
the way `sdcard/webcam/autoexec-diag.ash` does it a minute in; that variant was not tried for these
addresses.
