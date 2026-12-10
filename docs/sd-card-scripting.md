# SD-card scripting (autoexec.ash)

Česky: [sd-card-scripting.cs.md](sd-card-scripting.cs.md)

At boot the camera's RTOS looks for `autoexec.ash` in the root of the microSD card and runs it line by
line in its command shell. This is the standard debugging hook of Ambarella-based cameras, and on the
SJ10 Pro it is open. It gives access to RTOS memory, to the application's message queue and, through
an RPC call, to a shell on the Linux side.

Everything below was observed on firmware V0.2.5 (2023.04.21). Memory addresses are valid for that
version only.

## Basics

- Plain text file, one command per line, in the card's root directory. The project's files use Unix
  line ends.
- The script starts early, while the camera is still booting. Wait before you talk to the
  application.
- To stop it from running, delete the file in a card reader. In webcam mode the computer cannot see
  the card through the camera.
- On the RTOS side the card is drive `c:` (`c:\file.bin`). On the Linux side the same card is mounted
  at `/tmp/SD0`.

## Commands that were used

| Command | Meaning |
|---|---|
| `sleep N` | Wait N **milliseconds**. Not seconds: `sleep 15` is over before you notice |
| `readl ADDR` | Read a 32-bit word |
| `writel ADDR VALUE` | Write a 32-bit word to RAM |
| `savebin c:\FILE ADDR l LENGTH` | Save a memory range to the card |
| `saveimage c:\FILE ADDR l LENGTH` | Appeared in an early script with the same arguments; not examined further |
| `t app test uvc 1` / `0` | Set the "USB mode" setting to UVC / back to mass storage ([usb-webcam.md](usb-webcam.md)) |
| `t app msg MSG P1 P2` | Post a message to the camera application; numbers in decimal or hex |
| `t app jack`, `t app key` | Exist; not used and not examined |
| `t ipc rpc clnt exec2 'COMMAND'` | Run a shell command on the Linux side |
| `dmesg rtos` | Prints the RTOS log, but only to the UART |

`dmesg` describes itself like this:

```
Usage: dmesg [rtos|dsp|rtos_prefix] [on|off] - Print or control the kernel/dsp ring buffer
       dmesg [rtos|dsp] [-[num lines]|all] - Print ths last or all debug messages
```

Redirecting its output to a file on the card did not work. The way around it is below.

**Never use `t drv nand ...`.** Those commands operate on the flash directly.

## Timing

The time stamps in the RTOS log are milliseconds since start. Some reference points from one boot
with the webcam script:

| Time | Event |
|---|---|
| 0.45 s | USB device stack initialised |
| 1.96 s | `t app test uvc 1` executed (first line of the script) |
| 4.3 s | The application starts its live view |
| 4.6 s | The application receives the "USB connected" message |

So a script's first line runs about two seconds after power-on, and anything aimed at the application
should wait until the application is up. The webcam script waits 15 s, which is known to be enough; a
shorter wait was not tried.

## Running Linux commands

```
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
```

runs the command in the Linux system (BusyBox), with enough privileges to read the flash devices. Put
anything longer than a line into a shell script on the card. Facts about that environment, from the working camera:

- Root file system: read-only squashfs. Writable: `/tmp`, `/run`, `/pref` (all tmpfs) and the card.
- The flash partitions are `/dev/mtd0` … `/dev/mtd11` ([layout](boot-chain-and-nand.md#nand-layout)).
- `dd`, `md5sum`, `dmesg`, `lsmod` and `df` were used successfully.
- Whether the call waits for the command to finish was not checked. The scripts here do not rely on
  it: they guard themselves with a lock file in `/tmp`, so a repeated call does nothing.

When exactly Linux is ready to accept the call was not measured. The project's backup ran with a
script whose waits were, by mistake, only milliseconds long, and it worked anyway; the published
[backup script](../sdcard/backup/) waits 30 s instead and has not been re-run in that form.

## Reaching RTOS memory from Linux

The Linux side can read and write the RTOS's memory through `/dev/mem`, at the same addresses the
RTOS shell uses. BusyBox has `devmem`:

```sh
devmem 0x69f3fc 32          # read a word (here: the application's flag word)
devmem 0x42544bc 32 0       # write a word (here: the auto power-off idle counter)
```

This was checked by reading known code words of the `sys` image and the flag word. It makes a
running camera inspectable over telnet, without a card swap for every experiment, and it lets a
Linux script change RTOS state while the camera runs; the IP-camera script uses it to keep the
camera from switching off ([ip-camera.md](ip-camera.md#auto-power-off-without-a-battery)). A script
that writes should first compare a few code words with the values of the firmware it was written
for, as that script does.

The RTOS log buffer can be saved the same way, at any time and repeatedly:

```sh
devmem 0x18e0580 32                                            # write position; changes when the RTOS logs
dd if=/dev/mem of=/tmp/SD0/rtos.bin bs=4096 skip=16401 count=65   # the buffer starts at offset 0xc4c of the file
```

An idle RTOS writes nothing to its log, so polling the write position once per second and saving on
change records events such as a shutdown at the moment they happen.

## The web server shows the card

The Linux side runs a web server (`cherokee`) on port 80, and `/var/www/DCIM` is the root of the SD
card. Once the camera is on a network, `http://<address>/DCIM/<file>` returns any file on the card.
That is handy for fetching logs from a running camera, and it exposes everything else on the card
as well, for example a file with a WiFi password. The IP-camera script stops the server by default.

## Getting the RTOS log without a serial port

The RTOS keeps its log in a ring buffer in RAM. Save the buffer and the structure that holds its write
position, then decode on the computer:

```
savebin c:\prctl1.bin 0x18dffa0 l 0x608
savebin c:\rtoslog1.bin 0x4011c4c l 0x40000
```

```sh
python3 tools/analysis/declog.py /path/to/copied/files 1      # writes log1.flat.txt
```

- Buffer: `0x40000` bytes at `0x4011c4c`.
- Write position: the word at offset `0x5e0` of the block saved from `0x18dffa0`.
- `declog.py` unwraps the buffer if it has already wrapped, strips colour codes and puts the time
  stamp in front of every line.

Decoded lines look like this:

```
00000448 [USBD] USBX version : 2015 Ambarella Device Stack 1.1
00001962 Usage: t app test uvc on/off [on: 1/ off :0]
00001962 UVC on!
00004612 [App - Connected] <OnMessage> Received msg: 0xF0010399 (param1 = 0x0 / param2 = 0x0)
```

The log can contain network names and addresses once WiFi is in use. Read it before you share it.

`sdcard/webcam/autoexec-diag.ash` shows the pattern: do the experiment, `sleep 45000`, then save. The
saves happen a minute after boot, when the camera is idle.

## What went wrong along the way

- **Seconds versus milliseconds.** The early scripts assumed seconds.
- **Large saves at start-up hang the camera.** Scripts that saved big memory blocks right at the
  beginning made the working camera hang. They were removed from the card. Which line was responsible
  was not narrowed down. Saving later, as above, caused no trouble.
- **Messages sent too early are dropped.** See the webcam page for a worked example.
- **`autoexec.ash` cannot be replaced from Linux while the camera runs.** Copying a new file over
  it fails with "File exists". Other files on the card can be replaced.
- **A log file kept open is lost.** A script whose output was redirected to one file on the card
  for its whole run left a 0-byte file after a power cut. Append in pieces (`>> file`) instead.
- **Settings made in the menu may not survive.** A camera without a battery is switched off by
  cutting power; the auto power-off setting was back at its old value after the next start.

## Rules

- No `t drv nand ...`.
- No writes to flash from a script on a camera you want to keep. `writel` to RAM is gone after a power
  cycle; that is what makes these scripts safe to try.
- Every address here is for V0.2.5. On another firmware `writel` hits unrelated memory.
