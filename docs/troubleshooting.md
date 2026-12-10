# Troubleshooting and FAQ

Česky: [troubleshooting.cs.md](troubleshooting.cs.md)

## General

**Does this apply to my camera?**
Only if it is an SJ10 Pro Dual Screen of the "Dual" family (Broadcom WiFi, 256 MB NAND) and, for
everything that contains addresses, runs firmware V0.2.5 (2023.04.21). See [hardware.md](hardware.md).
Nothing was tried on a CT/RTL camera or on the plain SJ10 Pro.

**Can I brick a working camera with this?**
With the SD-card scripts as published: they write only to RAM and to the card. With the boot-ROM USB
tools: reading is harmless; writing registers, running code and above all AmbaUSB's download button are
not. The download erases the whole flash first.

**Do I need to open the camera or solder?**
No. Everything was done through the USB port, the SD card and two contacts in the battery compartment.

**My camera's battery is dead. Does that matter?**
Not for any of this. Both cameras ran from USB power with the battery removed.

**Which host systems were used?**
One Mac (Apple Silicon, macOS). The shell scripts use `ioreg`, `say`, `diskutil`; the C tools need
libusb and should build elsewhere, which was not tried.

## Boot-ROM USB mode

**The camera does not show up as `4255:0010`.**
The contacts must be shorted at the moment USB power arrives, the battery must be out, and the clip
must not touch the metal plate above the contacts. Run `tools/macos/usb-monitor.sh` to see what does
appear. If the camera shows up as `070a:4026`, it booted normally: the short was not in place.

**The ROM answered a few requests and then every read times out.**
Another program touched the device. Close everything that looks at USB devices (in this project:
Wattson, Helium, adb; also AmbaUSB if you are using the command-line tools). Then unplug and re-enter
the mode. Nothing else recovers it.

**`run_cam.sh` stops with "dram init".**
Check the path of the `.ads` file (`ADS=`). The one used here is `h22_lpddr3_456MHz.ads` from AmbaUSB
4.0.8. Other boards need other DDR settings; none were tried.

**`run_cam.sh` reports "no answer after stage ..."**
The stub did not return, or returned to a ROM that hangs. Unplug, re-enter, try again. The stub only
fits the one bootloader build that `patch_bld.py` accepts.

**`amba_nandid` prints `NAND ID: 00 00 00 00 00`.**
It always did. Use the stub's stage 1 ([reading-nand-over-usb.md](reading-nand-over-usb.md#reading-the-nand-id-only)).

**Can I flash single partitions with these tools?**
No, and on purpose. The stub's bootloader copy has erase and program disabled. All writing in this
project went through AmbaUSB.

## Flashing with AmbaUSB

**AmbaUSB says "Success" but the camera is still dead.**
"Success" refers to the upload. Look for the `Partition ...: Program OK` lines in the log (they need
Verify switched on and a raised message level). If those are all there and the camera still does not
boot, suspect the load map first: [unbricking.md](unbricking.md#the-ploadinfo-pitfall).

**How do I know whether my service ELF has the corrected load map?**
`build_elf.py` prints `PloadInfo rewritten, 15 words` when it patches. Running `--pload` again on the
result stops with "none of the OLD values were found". After flashing, read the user partition table
back and compare it with `pload.py diff`.

**The camera does not boot after flashing and a red LED blinks once per second.**
The blinking very likely comes from the charger chip (no battery) and tells nothing about the firmware.
Check from the computer whether a USB device appears instead.

**After the revival the camera lost its settings. Is calibration gone too?**
Yes. The programmer erases everything. The camera runs on defaults. Copying calibration from another
unit's backup was considered and not tried.

**Can I skip the donor camera and use the BST/BLD/PBA inside the service ELF?**
Unknown. The first attempt with an unmodified "pseudo N" ELF did not boot, and why was not
established. A build with the package's boot images, the V0.2.5 system and the corrected load map was
never tested. The donor's BST differs from the package's in eight words of DDR
settings.

**What caused the brick in the first place?**
Unknown. The camera stopped booting after an SD-card update with an unidentified file, and the first
service-file attempt then overwrote what was left of the evidence.

## SD-card scripts

**The script seems to do nothing.**
Check the name (`autoexec.ash`, in the root directory) and remember that `sleep` counts milliseconds.
Add a `savebin` of the RTOS log at the end and read what the firmware said
([sd-card-scripting.md](sd-card-scripting.md#getting-the-rtos-log-without-a-serial-port)).

**The camera hangs at boot with my script on the card.**
Remove the card. Scripts that saved large memory areas immediately at start did that here. Move the
save to a later point.

**Can I get the RTOS log with `dmesg rtos > c:\log.txt`?**
No. The output goes to the UART only. Save the ring buffer from RAM instead.

## Webcam

**The camera shows up as a webcam but there is no picture.**
The application chose MJPEG, which this firmware advertises and cannot send. Use the published
`autoexec.ash`, which removes MJPEG from the descriptor. If you wrote your own script, check with
`tools/webcam/uvc_desc` that only the H.264 format is left.

**It does not show up as a webcam at all.**
Wait 20 s after power-on. Check the firmware version: the script is for V0.2.5 only. Use
`autoexec-diag.ash` and look for `Received msg: 0xF0010399` and `[UVCD]` lines in the decoded log.

**Where did my SD card go?**
In webcam mode the camera does not present the card to the computer. Use a card reader.

**The camera no longer appears as a storage device after I removed the script.**
Boot once with `back-to-storage.ash` renamed to `autoexec.ash`.

**4K?**
3840×2160 gave frames in one test and none in another. Use 1080p.

**Windows or Linux?**
Not tried. The camera presents a UVC frame-based format with the H264 GUID; whether a given host
handles that is up to its driver.

## IP camera

Details for all of these: [ip-camera.md](ip-camera.md).

**The camera switches itself off after a few minutes.**
Auto power-off. Its menu setting does not survive a power cut on a camera without a battery. The
published `autoexec.ash` and `ipcam.sh` hold the timer back; check that both are on the card and
that the firmware is V0.2.5 (on another version the script leaves the timer alone).

**The stream stopped and the camera does not answer on the network.**
Touch the screen first. If the live picture appears, the camera runs and only WiFi is gone: most
likely the WiFi chip's firmware crashed. The script reloads it; wait a few minutes. `ipcam.log` on
the card tells what happened (`WiFi chip does not answer`, `WiFi recovery, attempt N`,
`recovered`).

**The camera never comes back after such a failure.**
Switch it off and on. Then put `DIAG=yes` into `ipcam.conf`, wait for the next failure and read
`ipcam.log` and `ipcam_dmesg.log`.

**The stream stutters, a few frames per second.**
Look at `wl rate` and `wl PM` over telnet. A link rate of a few Mbit/s means a disturbed band; use
the 5 GHz network. `wl PM` must be 0.

**Ping times of a second or more, lost pings.**
WiFi power save (`wl PM` = 2). The script sets it to 0 and re-applies it.

**Short outages of about a minute on 5 GHz.**
The router changed its channel (DFS). Fix the 5 GHz network to a channel from 36 to 48.

**`ipcam.log` is empty or missing.**
The script did not run: check the three file names on the card and that `ipcam.conf` has Unix or
DOS line ends and no quotes around the values. The log of the previous run is `ipcam.old.log`.

**I cannot reach the camera with telnet or a browser.**
With `TELNET=no` and without `WEB=yes` or `DIAG=yes` both are stopped on purpose.

**Is my WiFi password safe on the camera?**
It is in plain text on the card, and with the web server running anyone on the network can read it
at `http://<address>/DCIM/ipcam.conf`. Leave the web server stopped.

## Not covered

- Updating firmware from the SD card. The format of the update file and its check file is documented
  ([boot-chain-and-nand.md](boot-chain-and-nand.md#image-headers-and-the-update-file)), but the update
  process itself was not examined, and a failed SD update is how this project started.
- Serial console (UART). Never connected.
