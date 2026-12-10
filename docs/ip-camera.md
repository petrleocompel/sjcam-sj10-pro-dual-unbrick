# WiFi IP camera (RTSP)

Česky: [ip-camera.cs.md](ip-camera.cs.md)

> **Status: works on one camera, with two known weak points.** The camera joins a home WiFi network
> from an SD-card script, serves RTSP, runs from USB power without a battery and no longer switches
> itself off. The WiFi chip's firmware crashes now and then (six times in one day of testing, after
> 15 to 105 minutes); the script detects that and brings WiFi back. The recovery was seen working
> on two real crashes with an earlier, slower form of the script. The form published here was
> tested with simulated failures only. Scripts: [`sdcard/ip-camera/`](../sdcard/ip-camera/), tools:
> [`tools/ipcam/`](../tools/ipcam/).

Goal: use the camera as an IP camera over WiFi, powered from USB, without the battery, with the RTSP
server that the firmware's Linux side already contains. No firmware change and no write to flash.

Everything on this page was observed on one camera with firmware **V0.2.5 (2023.04.21)**, one home
router and one day of testing. Addresses are for that firmware only.

## What the firmware already provides

- The Linux side starts `AmbaRTSPServer` at boot. The camera application starts a live view for it a
  few seconds after boot ([usb-webcam.md](usb-webcam.md)).
- The stream is at `rtsp://<address>/live` (a second name, `liveMain`, exists in the binary and was
  not tried). Measured: H.264, 1280×720, 29.97 frames per second, about 0.8 Mbit/s.
- WiFi scripts are in `/usr/local/share/script/`: `wifi_start.sh`, `sta_start.sh` (client mode with
  `wpa_supplicant` and `udhcpc`), `load.sh` / `unload.sh` (load and remove the `bcmdhd` driver). They
  read `/pref/wifi.conf`; the default file in the same directory has `WIFI_MODE=ap`.
- The WiFi chip is a Broadcom BCM4345 on SDIO (`chipnum 0x4345`, revision 9; chip firmware
  7.45.96.123, file `fw_bcm43456c5_ag_apsta.bin`; driver `bcmdhd` 100.10.545.16). `wl bands` reports
  `b a`: it works on **2.4 GHz and 5 GHz**. The country setting is `JP`. The driver reports
  `WL_REG_ON=-1`: Linux has no GPIO to switch the chip's power.
- The `wl` tool is in the root file system. BusyBox has `wget`, `tftp`, `md5sum`, `wpa_cli`,
  `devmem`; it has no `paste`.
- A telnet server runs with a **root login without a password**.
- A web server (`cherokee`) runs on port 80, and **`/var/www/DCIM` is the root of the SD card**. See
  [Security](#security).

## How the script joins the network

`autoexec.ash` (RTOS) waits for Linux and runs `ipcam.sh` through
`t ipc rpc clnt exec2 '...'` ([sd-card-scripting.md](sd-card-scripting.md)). `ipcam.sh` then:

1. copies the default `wifi.conf` to `/tmp`, sets `WIFI_MODE=sta` and `STA_SKIP_SCAN=no`, and adds
   `ESSID` and `PASSWORD` from `ipcam.conf` on the card;
2. makes a copy of `wifi_start.sh` in which `/pref/wifi.conf` is replaced by the file in `/tmp`, and
   runs it. The firmware's own configuration in `/pref` is not touched (on this camera `/pref` is
   a RAM disk; the firmware's start-up script would bind it to the internal flash drive if a `pref`
   directory existed there);
3. tries the network `ESSID2` with the same password if the first one cannot be joined;
4. switches WiFi power save off (`wl PM 0`) and keeps it off;
5. stops telnet (`TELNET=no`) and the web server (unless `WEB=yes`);
6. stays in a loop that keeps the camera from switching off and brings WiFi back after a failure.
   Both are described below.

In the last runs the camera had its address at a Linux uptime of 20 to 31 s, that is 8 to 19 s
after the script started.

`autoexec.ash` also runs `t app test uvc 1`. Without it, a computer on the USB cable makes the
camera switch to card-reader mode, which stops the live view and with it the stream.

The password is filtered out of `ipcam.log`. The firmware's `sta_start.sh` copies the generated
`wpa_supplicant.conf` (with the password) to the card if a directory `MISC` exists there; a card
without that directory gets no such copy.

## Auto power-off without a battery

The camera has an "auto power-off" menu setting. Two things went wrong with it:

- With the setting active the camera switched itself off a few minutes after the last touch of a
  button or the screen.
- Switching it off in the menu **did not last**. After the next start it was active again with
  3 minutes. The camera runs without a battery and is switched off by cutting USB power, so the
  application never gets to save its settings. That is the presumed reason; it was not examined
  further.

What the firmware does (`sys` image, see [firmware-analysis.md](firmware-analysis.md)):

| Address | What |
|---|---|
| `0x89b5c` | Timer handler, runs once per second |
| `0x42544b0` | Its state structure |
| `0x42544b4` (`+4`) | 1 while the timer is registered |
| `0x42544b8` (`+8`) | Mode: 1 = 180 s, 2 = 300 s, 3 = 600 s, any other value = `0xffff` s |
| `0x42544bc` (`+0xc`) | Idle seconds counted so far |
| `0x89c30` | Sets the mode; mode 0 unregisters the timer |
| `0x89cd0` | Resets the counter |
| `0x34444` | Activity check called by the handler |
| `0xE0010011` | Power-off message posted when the counter reaches the limit (handled near `0x85f4c`) |

The fix has two parts:

- `autoexec.ash` writes 0 to the mode word (`writel 0x42544b8 0x0`), which raises the limit to
  `0xffff` seconds (about 18 hours).
- `ipcam.sh` writes 0 to the counter every 20 s from Linux (`devmem 0x42544bc 32 0`). Linux's
  `/dev/mem` reaches the RTOS memory at the same addresses. Before the first write the script
  compares two code words of the handler (`0x89b68` = `0xE3500002`, `0x89b6c` = `0x089DA818`); on
  any other firmware they differ and the script leaves memory alone.

With this the camera ran 108 minutes and later 3.5 hours (12 900 s) until it was restarted by hand;
the monitor log shows the counter never above 29.

## The WiFi chip's firmware crashes

This took most of the day to find, because from the outside every failure looks the same: the
stream stops and the camera no longer answers on the network. The camera itself keeps running; its
screen is dark only because of the screen saver, and a touch shows the live picture.

What happens, from the kernel log (driver loaded with `dhd_msg_level=0x01`, which `DIAG=yes` does):

```
[dhd] INTERNAL ERROR: FIRMWARE HALTED : set BUS DOWN
[dhd] CONSOLE: TRAP 4(25fec0): pc 1b233e, lr 1b233b, sp 25ff18, cpsr 6000019f, spsr 600001bf
[dhd] CONSOLE: 001639.616   dfsr 80d, dfar 0
Dongle trap type 0x4 @ epc 0x1b233e, cpsr 0x6000019f, spsr 0x600001bf, sp 0x25ff18, lp 0x1b233b, ...
[dhd] CFG80211-ERROR) wl_cfg80211_hang : In : chip crash eventing, reason=0x8002
```

- The chip's own firmware takes a data abort on address 0 (`dfar 0`), at the same program counter
  (`1b233e`) in both crashes for which the dump was captured.
- Afterwards every command to the chip times out (`dhd_bus_rxctl: resumed on timeout`, error −110)
  and `wl` answers `wl driver adapter not found`.
- Before the trap the chip's console shows, every 30 s,
  `wlc_wsec_recvdata_decrypt ICV error using key index 1, dropping multicast frame ... from <AP>`.
  Whether that is related is not known.
- Seen six times, 869 s, 918 s, 1030 s, about 1400 s, 1652 s and 6294 s after start.

**The trigger is not known.** Ruled out: the power source (it happened on a computer's USB port and
on a 5 V / 30 W charger), the diagnostic memory dumps, and the RTOS. Candidates that were not
separated: heat (the camera gets warm), the DFS channel, power save being off, the group-key errors
above. An earlier theory, that the RTOS stops WiFi 15 minutes after Linux reports "network ready",
was **not confirmed**; the script still suppresses that report (`SendToRTOS net_ready 1`), which
does no harm.

### Recovery

The watchdog loop in `ipcam.sh` asks the chip for its power-save mode every 5 s. Note that `wl`
prints its error message to standard output, so the script checks that the answer is a number.
When the chip does not answer:

1. The driver is removed (`unload.sh`). On a crashed chip this takes about 36 s of timeouts.
2. The SDIO card is "pulled" and "inserted" through `/proc/ambarella/mmc_fixed_cd`, with a wait
   for the device to disappear and to appear again. The firmware's own script does the same when
   WiFi is switched on.
3. The driver is loaded again, which downloads the chip firmware.
4. If the chip still does not answer, steps 1–3 are repeated, four times at most.
5. The network is joined as at start.

Why step 4 exists:

- After both real crashes the chip was **not usable after the first new firmware download**. The
  driver found it and reported `dhd_bus_start failed to sync with dongle`; scans timed out. The
  second download worked. In the first crash the failed download was done without the card
  re-detect of step 2 and the successful one with it; in the second crash both were done with it.
  So the re-detect alone is not what revives the chip, and whether it is needed at all was not
  separated.
- On a healthy chip a reload sometimes fails at the probe
  (`bcmsdh_sdmmc: probe of mmc0:0001:1 failed with error -110`) and the next one works. The
  pattern is not understood. With the published loop the first reload failed and the second worked
  in both simulated tests. With the version before it the first reload worked in both. A version
  that always reset the chip twice saw its first reload work and its second fail, every time, and
  never recovered. That is why the loop asks the chip after every reload instead of assuming, and
  why a chip that answers is not reset again.

Results:

| Script version | Event | Outage |
|---|---|---|
| Driver reload alone, then (next attempt) reload with card re-detect | Real crash at 1652 s | 254 s |
| One reset with card re-detect per attempt, then a full join (two attempts needed) | Real crash at 6294 s | 174 s |
| Same | Simulated failure, twice | 29 s, 11 s |
| Always two resets | Simulated failure | Never recovered (see above) |
| **Published: reset until the chip answers** | Simulated failure, twice | 20 s, 30 s |
| **Published** | Real crash | Not seen yet |

A failure is simulated with `touch /tmp/ipcam.test_dead` on the camera
([`tools/ipcam/simtest.py`](../tools/ipcam/)). The chip is healthy in that test, so it says little
about a real crash. If the published loop should not cope with one, it falls back to what the first
version did: when joining fails, the next attempt resets the chip again.

## DFS channels

The router's 5 GHz network was on channel 60 (80 MHz wide), a DFS channel. In one run the router
moved to channel 56 by itself; the camera was off the network for 83 s and then re-joined without
help from the script. A router that has to leave a channel because of radar does that to every
client. If the router lets you, fix the 5 GHz network to a channel from 36 to 48. Whether that also
helps against the chip crashes was not tested.

## Measurements

One camera, powered from a computer's USB port without a battery, one home router.

| | 2.4 GHz, channel 13 | 5 GHz, channel 60 / 56 (80 MHz) |
|---|---|---|
| Signal / noise at the camera | −61 dBm / −78 dBm | −66 dBm / −82 dBm |
| Link rate (`wl rate`) | 5.5 Mbit/s | 175–390 Mbit/s |
| RTSP over TCP, 20 s | 64–87 frames (3–6 per second) | 580 frames (30 per second) |
| RTSP over UDP, 20 s | 581 frames, 12 packets missed | 607 frames, none missed |

On 2.4 GHz the driver counters showed 25 589 retransmissions for 8 353 transmitted frames and
634 094 carrier-sense glitches in about ten minutes: the band was heavily disturbed at the camera.
Whether that was the neighbourhood, channel 13 at the edge of the band, or noise from the USB cable
was not separated. On the same router's 5 GHz network the stream ran at full frame rate.

**WiFi power save.** The driver starts with `wl PM` = 2. Ping times were then 1.2–1.5 s, sometimes
several seconds, and single pings were lost. With `wl PM 0` they were 10–65 ms. After the camera
re-associated with the access point the value was back at 2, so the script re-applies it.

**Switching the network without a restart** (over telnet, for tests):

```sh
wpa_cli -i wlan0 set_network 0 ssid '"other network"'
wpa_cli -i wlan0 reassociate
```

## Diagnostics

With `DIAG=yes` in `ipcam.conf` the script leaves telnet and the web server running and writes to
the card:

| File | Content |
|---|---|
| `ipcam.log`, `ipcam.old.log` | What the script did in this run and in the previous one. Lines that start with `==` are its own; the rest is output of the firmware's scripts |
| `ipcam_mon.log` | Every 15 s: uptime, `wl PM`, signal, link rate, whether the interface has an address, and the three auto power-off words |
| `ipcam_dmesg.log` | The Linux kernel log, appended every 15 s. Contains the chip's trap dump after a crash |
| `ipcam_rtos.bin`, `ipcam_rtos.txt` | The RTOS log buffer, saved whenever the RTOS writes to it ([sd-card-scripting.md](sd-card-scripting.md#reaching-rtos-memory-from-linux)) |

The files can be read from a running camera with `curl http://<address>/DCIM/ipcam.log`, which is
how the crashes were watched without touching the card. The kernel log contains network names and
hardware addresses of the networks around you; read it before you share it.

Tools for working over the network are in [`tools/ipcam/`](../tools/ipcam/): run commands over
telnet, find the camera, watch it, wait for a recovery, replace the script on the card of a running
camera.

Things that cost time:

- A log file written through a redirection that stays open for the whole run was empty (0 bytes)
  after a power cut. The script appends in pieces instead.
- `autoexec.ash` cannot be replaced from Linux while the camera runs ("File exists"). `ipcam.sh`
  can.
- An interface keeps its old address after the chip is gone. The script clears the address before
  it joins, otherwise "has an address" is true at once.
- Single lost pings (power save) are not an outage. The tools count two misses.
- "The camera is off" reported from the stream alone was wrong more than once. Touch the screen.

## Recommendations

- Use a 5 GHz network if the router has one and the signal reaches the camera, on a fixed channel
  from 36 to 48 if possible. Put the 2.4 GHz network in `ESSID2` as a fallback.
- If the stream stutters over TCP, try UDP (`ffmpeg -rtsp_transport udp`), and the other way round.
- Give the camera a fixed address in the router.
- Make the program that reads the stream reconnect by itself. Outages of half a minute to a few
  minutes are to be expected.
- Leave the battery out if you do not want it on charge all the time. The camera runs from USB
  power alone.

## Security

- **Telnet:** root, no password. `TELNET=no` stops it once WiFi is up.
- **Web server:** `http://<address>/DCIM/` shows the whole card, **including `ipcam.conf` with the
  WiFi password**. The script stops the web server unless `ipcam.conf` says `WEB=yes` or
  `DIAG=yes`.
- **`DIAG=yes` leaves both running.** Use it for debugging on a network you trust, then remove it.
- **RTSP:** no authentication. Keep the camera on a trusted network and do not forward its ports.
- The card holds the WiFi password in plain text.
- The firmware also runs Ambarella remote-API daemons. They were not examined.

## Firmware notes on WiFi control

Found while following the theory that the RTOS switches WiFi off; none of it is used by the script.

| Address / item | What |
|---|---|
| `0x422300` / `0x422394` | `AmpNetCtrl_WifiStop` / `AmpNetCtrl_WifiStart` |
| `0x8a6bc` | The application's WiFi stop; handler 205, message `0xF0FF013C` |
| `0xF0FF013D` | Message for handler 206 |
| `0x3ba54` | WiFi tick; preference 182 is "WiFi on/off"; wanted state in `[0x4254548]`, current state in `[0x425454c]` |
| `wifi_stop.sh fast` | What the RTOS runs on the Linux side to stop WiFi |

## Open

- [ ] The published recovery loop on a real chip crash.
- [ ] The cause of the chip crashes. Next experiments: a non-DFS channel, `wl PM 2`, 2.4 GHz only,
      cooling.
- [ ] Whether the camera's own WiFi menu setting (off during all tests) plays a role.
- [ ] A run of a day or more, and behaviour after the router restarts.
- [ ] Heat and power draw on USB power without a battery. The camera is warm to the touch after an
      hour and can still be held.
- [ ] Stream settings (resolution, bit rate) and the `liveMain` stream name.
- [ ] Authentication for RTSP.
