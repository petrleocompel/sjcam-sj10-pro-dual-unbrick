# Backup of a working camera

Česky: [README.cs.md](README.cs.md)

Copies every flash partition that the camera's Linux side can see to the SD card. Read-only for the
camera. Make this backup **before** you experiment with a working camera, and keep it private: it
contains your unit's calibration and settings.

## Use

1. Copy `autoexec.ash` and `dump.sh` to the root of a card with at least 300 MB free.
2. Insert the card, power the camera from USB, switch it on and leave it alone for several minutes.
3. Put the card into a reader. The backup is complete when `backup/DONE.txt` exists.
4. Delete `autoexec.ash` and `dump.sh` from the card.

`autoexec.ash` (RTOS side) waits 30 s for Linux to come up and then asks it to run `dump.sh`; it asks
a second time 30 s later in case the first call came too early. `dump.sh` protects itself with a lock
file, so it runs only once per boot.

## Result (firmware V0.2.5, Kioxia 256 MB NAND)

`backup/log.txt` records `/proc/mtd`, mounts, modules and an MD5 for every image; `backup/dmesg.txt`
is the kernel log. Compare the MD5 values with the files after copying them to your computer.

| File | Partition | Size | Content |
|---|---|---|---|
| `mtd0.bin` | VENDOR_DATA | 0x20000 | NAND block 1: the user partition table, including the load map (PloadInfo) at offset `0x454` |
| `mtd1.bin` | SYS_SW | 0x2a00000 | RTOS system image |
| `mtd2.bin` | DSP_uCode | 0x600000 | DSP code |
| `mtd3.bin` | SYS_DATA | 0x3000000 | ROM file system |
| `mtd4.bin` | LINUX_Kernel | 0xa00000 | Linux kernel |
| `mtd5.bin` | LINUX_RFS | 0x3c00000 | Linux root file system (squashfs) |
| `mtd6.bin` | LINUX_HIBER_IMG | 0x3040000 | |
| `mtd7.bin` | VIDEO_REC_IDX | 0xd80000 | |
| `mtd8.bin` | CALIB | 0x280000 | **Calibration of this unit** |
| `mtd9.bin` | USER_SETTING | 0x1c0000 | **Settings of this unit** |
| `mtd10.bin`, `mtd11.bin` | DRIVE_A, DRIVE_B | 0x680000 each | |

About 245 MB in total.

**Not included:** NAND blocks 0 and 2–19, which hold the bootstrap (BST), the system partition table,
the bootloader (BLD), the firmware updater (PBA) and ATF. Linux has no partition for them. They can be
read in the boot-ROM USB mode with `tools/stub/run_cam.sh`.

## Status of this script

`dump.sh` is the script that produced the project's backup (output directory and messages renamed to
English, logic unchanged).

`autoexec.ash` is **not** the file that was run. The original looked like this:

```
sleep 8
saveimage c:\rtos_test.bin 0x10000000 l 0x40000
sleep 25
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
sleep 25
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
...                                   (the last two lines nine times in all)
```

It was written in the belief that `sleep` counts seconds. It counts milliseconds, so the waits were
8 ms and 25 ms, and it is not understood why one of the calls still reached Linux at the right moment
(the log shows `dump.sh` starting about three seconds after the kernel set its clock). The project
notes also record that SD scripts which save large memory blocks at start-up made the working camera
hang, without saying which script it was; the `saveimage` line is the obvious suspect here. The
version in this directory therefore drops that line and uses waits whose unit is known. It is built
from commands that were each verified elsewhere (`sleep 15000` in the webcam script, the `exec2` call
here), but **this exact file has not been run**. If nothing happens, lengthen the first wait.
