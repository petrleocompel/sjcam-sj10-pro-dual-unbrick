# macOS helpers

Česky: [README.cs.md](README.cs.md)

Shell scripts that watch the USB bus through `ioreg`. All three are read-only: they inspect the I/O
registry and never open a device. macOS only. They speak short prompts with `say`.

| File | Usage | What it is for |
|---|---|---|
| `usb-monitor.sh` | `./usb-monitor.sh` | Runs until Ctrl+C and announces every new USB device. Says "Ambarella found" when a device with vendor ID `4255` appears, which is the moment to release the clip when entering the boot-ROM USB mode. |
| `guard.sh` | started next to AmbaUSB | While AmbaUSB runs, logs which process holds each USB device open and warns aloud if any other program touches one. The boot ROM stopped answering whenever that happened. |
| `usbwatch.sh` | `./usbwatch.sh LOGFILE` | Logs every change of the USB device list and stops 20 s (`SETTLE=`) after a new device appeared. Used to see what the camera enumerates as after a boot. |

Starting AmbaUSB with a session log and the guard, as it was done for every flashing attempt
(`N` is a run number of your choice, `LOGDIR` any directory outside the repository):

```sh
(/bin/sleep 4; ./guard.sh >> "$LOGDIR/guardN.log" 2>&1) &
exec script -q "$LOGDIR/ambausb-runN.log" /Applications/AmbaUSB.app/Contents/MacOS/AmbaUSB
```

The AmbaUSB log is the only place where the result of the flash programming shows up; see
[docs/unbricking.md](../../docs/unbricking.md).
