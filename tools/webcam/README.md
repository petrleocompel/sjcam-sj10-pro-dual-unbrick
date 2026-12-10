# Webcam tools

Česky: [README.cs.md](README.cs.md)

Tools around the USB webcam mode. The ready-made SD-card script is in
[sdcard/webcam](../../sdcard/webcam/); the explanation is in
[docs/usb-webcam.md](../../docs/usb-webcam.md).

| File | What it does | Effect on the camera |
|---|---|---|
| `mk_uvc_script.py` | Generates `autoexec.ash` (and with `--diag` the diagnostic variant) from the V0.2.5 `sys` image. Refuses any other image. | None (works on files) |
| `uvc_desc.c` | Prints the configuration descriptor of the camera in webcam mode, including the UVC class-specific descriptors. | Read-only (descriptor requests) |
| `camtest.swift` | Lists the formats macOS offers for the camera and counts delivered frames for a chosen format or for the system default. | Opens a video stream, like any camera application |
| `uvc_collect.sh` | Logs USB changes during an experiment and afterwards copies diagnostic files from the SD card. | Read-only on USB; reads the card |
| `uvc_deploy_and_test.sh` | One full test round: put a script on the card, wait for the webcam, dump descriptor and formats, test the system default twice. | **Writes to the SD card volume and deletes old diagnostic files on it.** Opens a video stream. |

## Build

```sh
brew install libusb     # for uvc_desc
make                    # uvc_desc and camtest
```

Assumptions: libusb from Homebrew on Apple Silicon macOS (override with `LIBUSB_PREFIX=` or
`LIBUSB_CFLAGS=`/`LIBUSB_LIBS=`), and `swiftc` from Xcode or the Command Line Tools. `camtest` and the
two shell scripts are macOS-only. The first run of `camtest` asks for camera permission for your
terminal.

## Regenerating the SD-card script

```sh
python3 ../service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/
python3 mk_uvc_script.py fw/sys.bin autoexec.ash
python3 mk_uvc_script.py fw/sys.bin autoexec-diag.ash --diag
```

Both outputs are byte-identical with the files in `sdcard/webcam/`, so you only need this if you want
to change something: a different default resolution (`bDefaultFrameIndex`), a shorter wait, or more
diagnostics.

## Checking a camera

```sh
./uvc_desc                 # descriptor of 4255:00bf
./camtest                  # format list
./camtest 2 5              # open format 2 for 5 s and count frames
./camtest 0 7 default      # let the system choose, count frames for 7 s
```

With the published script macOS offered these formats (`camtest` without arguments). H.264 shows up
under the FourCC `2vuy` because the system decodes it before handing frames to applications:

| Index | FourCC | Resolution | Frame rates |
|---|---|---|---|
| 0 | `2vuy` | 848×480 | 30, 25, 20, 15, 10, 5 |
| 1 | `2vuy` | 1280×720 | 30, 25, 20, 15, 10, 5 |
| 2 | `2vuy` | 1920×1080 (active by default) | 30, 25, 20, 15, 10, 5 |
| 3 | `2vuy` | 2880×2160 | 30 |
| 4 | `2vuy` | 3840×2160 | 30 |
