#!/bin/bash
# uvc_deploy_and_test.sh SCRIPT.ash OUTDIR
# One test round for a webcam script:
#   1. waits for the SD card in the Mac's reader, copies SCRIPT.ash onto it as autoexec.ash,
#      DELETES earlier diagnostic files from the card (prctl*.bin, rtoslog*.bin, desc*.bin, ._*) and ejects it
#   2. waits until the camera (card inserted, connected by USB, switched on) shows up as "Amba Video ..."
#   3. dumps its UVC descriptor and format list and checks twice whether the system gets frames with
#      its default settings
# CARD is the mount point of the SD card (default /Volumes/NO_NAME). Check it before you start: the
# script writes to and deletes files on that volume. Build ./uvc_desc and ./camtest first (make).
# macOS only (ioreg, diskutil, say).
SRC="$1"; OUT="$2"; [ -f "$SRC" ] && [ -n "$OUT" ] || { echo "usage: uvc_deploy_and_test.sh SCRIPT.ash OUTDIR" >&2; exit 2; }
D="$(cd "$(dirname "$0")" && pwd)"; CARD="${CARD:-/Volumes/NO_NAME}"
for f in "$D/uvc_desc" "$D/camtest"; do [ -x "$f" ] || { echo "missing: $f (run make in $D)" >&2; exit 2; }; done
mkdir -p "$OUT"
speak() { [ -n "$QUIET" ] || say "$1" 2>/dev/null; }
end=$(( $(date +%s) + 2400 ))
until [ -d "$CARD" ] || [ "$(date +%s)" -ge "$end" ]; do /bin/sleep 1; done
[ -d "$CARD" ] || { echo "the card did not show up at $CARD"; exit 1; }
/bin/sleep 2
/bin/cp -X "$SRC" "$CARD/autoexec.ash" && /bin/rm -f "$CARD"/prctl*.bin "$CARD"/rtoslog*.bin "$CARD"/desc*.bin "$CARD"/._*
cmp "$SRC" "$CARD/autoexec.ash" && echo "$(date +%T) script is on the card"
sync; diskutil eject "$CARD"; speak 'The card is ready, put it into the camera'
until ioreg -r -c IOUSBHostDevice -l -w0 | grep -q 'Amba Video' || [ "$(date +%s)" -ge "$end" ]; do /bin/sleep 1; done
ioreg -r -c IOUSBHostDevice -l -w0 | grep -q 'Amba Video' || { echo "the webcam did not show up"; exit 2; }
echo "$(date +%T) webcam on USB"; /bin/sleep 6
"$D/uvc_desc" 4255 00bf > "$OUT/desc.txt" 2>&1; grep -c 'cs:' "$OUT/desc.txt"
"$D/camtest" > "$OUT/formats.txt" 2>&1; /bin/cat "$OUT/formats.txt"
echo "== system default"; "$D/camtest" 0 7 default 2>&1 | grep -E 'result|keeping'
echo "== once more"; "$D/camtest" 0 5 default 2>&1 | grep -E 'result'
speak 'Test finished'
