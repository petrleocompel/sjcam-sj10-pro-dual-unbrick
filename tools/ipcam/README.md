# IP-camera helpers

Česky: [README.cs.md](README.cs.md)

Tools for working with a camera that runs [`sdcard/ip-camera/`](../../sdcard/ip-camera/) and is on
your network. They talk to the camera's Linux side over telnet (root, no password) and to its web
server, so they work only while those are running: with `DIAG=yes` in `ipcam.conf`, or without
`TELNET=no` (and with `WEB=yes` for `wait_recovery.sh`).

Background: [docs/ip-camera.md](../../docs/ip-camera.md).

Requirements: Python 3, bash, `curl`, `ping`. Developed on macOS.

| File | Usage | What it does | Changes on the camera |
|---|---|---|---|
| `cam_telnet.py` | `cam_telnet.py IP 'command' ...` | Runs shell commands on the camera and prints their output. Waits about 3 s per command; start longer jobs in the background on the camera and read the result later | Whatever your command does |
| `find_rtsp.py` | `find_rtsp.py 192.168.1 [--exclude ip,ip]` | Lists the hosts of a /24 network with an open RTSP port. For finding the camera's address | None |
| `live_mon.sh` | `live_mon.sh OUTDIR IP [MAXUPTIME]` | Logs uptime, power-save mode, link rate and signal every 20 s and reports outages | None |
| `wait_recovery.sh` | `wait_recovery.sh OUTDIR IP [MINUTES]` | Waits until `ipcam.log` on the camera shows a new WiFi recovery, and keeps a copy of the log | None |
| `simtest.py` | `simtest.py IP` | Makes the script's watchdog believe that the WiFi chip crashed and measures the outage with ping | The camera leaves the network for about half a minute |
| `push_script.sh` | `push_script.sh CAMERA_IP MY_IP FILE [restart]` | Replaces `ipcam.sh` on the card of a running camera: serves the file over HTTP once, lets the camera fetch it, compares MD5, copies it to the card. With `restart` the running script is replaced as well | Overwrites `ipcam.sh` on the card |

Examples:

```sh
python3 find_rtsp.py 192.168.1
python3 cam_telnet.py 192.168.1.50 'cat /proc/uptime' 'wl PM; wl rate; wl rssi'
curl http://192.168.1.50/DCIM/ipcam.log | grep '^=='
./live_mon.sh /tmp/cam 192.168.1.50 7200
python3 simtest.py 192.168.1.50
./push_script.sh 192.168.1.50 192.168.1.10 ../../sdcard/ip-camera/ipcam.sh restart
```

## Status

`cam_telnet.py`, `find_rtsp.py` and `push_script.sh` were run in this form. `live_mon.sh`,
`wait_recovery.sh` and `simtest.py` were used with Czech messages; here the messages are translated
and `wait_recovery.sh` looks for the English log lines of the published `ipcam.sh`. The translated
files were only syntax-checked.

## Notes

- `autoexec.ash` cannot be replaced over the network: the camera refuses to overwrite it while it
  runs. Put the card into a reader for that.
- A camera that has `TELNET=no` and no `DIAG=yes` cannot be reached by any of these tools. That is
  the intended state for normal use.
- Do not point `find_rtsp.py` at networks that are not yours.
