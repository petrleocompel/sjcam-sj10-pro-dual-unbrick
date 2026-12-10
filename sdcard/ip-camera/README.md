# WiFi IP camera (RTSP)

Česky: [README.cs.md](README.cs.md)

Makes the camera join your WiFi network as a client at every boot. The firmware's own RTSP server
then serves the live picture at `rtsp://<camera address>/live`. The script also keeps the camera
from switching itself off and brings WiFi back when the WiFi chip's firmware crashes.

Background, measurements and open problems: [docs/ip-camera.md](../../docs/ip-camera.md).

**Firmware V0.2.5 (2023.04.21) only.**

## Use

1. Copy `autoexec.ash` and `ipcam.sh` to the root of a FAT32 microSD card.
2. Copy `ipcam.conf.example` to the card as `ipcam.conf` and fill in your network:

   ```
   ESSID=name of the network
   PASSWORD=its password
   TELNET=no
   ```

   If your router has a 5 GHz network, use that one and put the 2.4 GHz network in `ESSID2`
   (see the documentation page for why).
3. Insert the card, connect USB power, switch the camera on. The battery is not needed. Within
   about half a minute the camera is on the network. Find its address in your router's client list
   and give it a fixed address there.
4. Open `rtsp://<address>/live` in VLC, ffmpeg, or a recorder. The picture is 1280×720 H.264,
   about 30 frames per second.

You do not have to change the auto power-off setting in the menu; the script deals with it.

To undo: delete the three files from the card.

## ipcam.conf

| Line | Meaning |
|---|---|
| `ESSID=` | Network name. Spaces are fine, no quotes |
| `PASSWORD=` | Its password |
| `ESSID2=` | Optional fallback network with the same password, tried when the first cannot be joined |
| `TELNET=no` | Stops the telnet server once WiFi is up |
| `WEB=yes` | Leaves the camera's web server running. **It shows the whole card, including this file**, at `http://<address>/DCIM/`. Without this line the script stops it |
| `DIAG=yes` | Diagnostics: logs to the card (below) and **leaves both telnet and the web server running**, whatever the lines above say |

## What the files do

| File | Runs in | Purpose |
|---|---|---|
| `autoexec.ash` | RTOS | Sets the USB mode to UVC so that a computer on the USB cable does not switch the camera to card-reader mode (which stops the stream); waits 12 s for Linux; sets the auto power-off mode word to 0; starts `ipcam.sh` |
| `ipcam.sh` | Linux | Builds a WiFi configuration in `/tmp` from the firmware's default plus your `ipcam.conf` and runs the firmware's own `wifi_start.sh` on it; turns WiFi power save off; resets the RTOS's idle counter every 20 s; watches the WiFi chip and reloads it after a crash |
| `ipcam.conf` | – | Your network name and password. Never commit it; `.gitignore` excludes it |

Nothing is written to the camera's flash. The WiFi name and password exist only on the card.

## Files the script writes to the card

| File | When | Content |
|---|---|---|
| `ipcam.log` | Always | What happened since the last start; the password is filtered out. Lines starting with `==` come from `ipcam.sh` itself |
| `ipcam.old.log` | Always | The same for the previous run |
| `ipcam_mon.log`, `ipcam_dmesg.log`, `ipcam_rtos.bin`, `ipcam_rtos.txt` | `DIAG=yes` | WiFi state every 15 s, the Linux kernel log, the RTOS log buffer. They grow; delete them now and then. They contain names and hardware addresses of the networks around you |

## Security

- The firmware runs a **telnet server with a root login and no password**. `TELNET=no` stops it once
  WiFi is up.
- The firmware runs a **web server that shows the SD card**, and with it `ipcam.conf` and your WiFi
  password. The script stops it unless you ask otherwise.
- `DIAG=yes` switches both protections off. Remove the line when you are done debugging.
- The RTSP stream has **no password**. Anyone on the same network can watch it. Do not expose the
  camera to the internet.
- The card holds your WiFi password in plain text.

## Status

Verified on one camera (firmware V0.2.5, macOS client, ffmpeg): joining, streaming on 5 GHz at
30 frames per second, 3.5 hours without the camera switching off, recovery of WiFi after two real
crashes of the chip firmware (outages of about 4 and 3 minutes) with an earlier form of the
recovery code.

Not verified:

- The recovery loop as published has only seen simulated failures (outages of 20 s and 30 s). A real
  crash has not happened under it yet.
- `ipcam.sh` here is the script that ran on the camera with its messages and function names
  translated to English. The translated file itself was only syntax-checked.
- Runs longer than a few hours.
