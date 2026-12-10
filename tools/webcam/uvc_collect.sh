#!/bin/bash
# uvc_collect.sh OUTDIR
# Logs changes on the USB bus (read-only) while you run an experiment with the camera, then, once the
# SD card is back in the Mac's reader, copies the diagnostic files (*.bin, *.txt) from it into OUTDIR.
# Stops when the card volume appears, 50 s after the last USB device appeared, or after 40 minutes.
# CARD is the mount point of the SD card (default /Volumes/NO_NAME). macOS only (ioreg, say).
OUT="$1"; [ -n "$OUT" ] || { echo "usage: uvc_collect.sh OUTDIR" >&2; exit 2; }
CARD="${CARD:-/Volumes/NO_NAME}"
mkdir -p "$OUT"; LOG="$OUT/usb.log"; : > "$LOG"
speak() { [ -n "$QUIET" ] || say "$1" 2>/dev/null & }
snap() { ioreg -r -c IOUSBHostDevice -l -w0 | grep -E '"USB Product Name"|"idVendor"|"idProduct"|"bDeviceClass"' | tr -s ' |' ' ' | sort -u | tr '\n' ';'; }
prev="$(snap)"; echo "$(date +%T) START ${prev:-(none)}" >> "$LOG"; end=$(( $(date +%s) + 2400 )); hit=0
while [ ! -d "$CARD" ] && [ "$(date +%s)" -lt "$end" ]; do
  cur="$(snap)"
  if [ "$cur" != "$prev" ]; then echo "$(date +%T) ${cur:-(none)}" >> "$LOG"; prev="$cur"
    if [ -n "$cur" ]; then hit=$(date +%s); ioreg -r -c IOUSBHostDevice -l -w0 > "$OUT/ioreg-$(date +%H%M%S).txt"; speak 'The camera showed up'; else hit=0; fi
  fi
  [ "$hit" -gt 0 ] && [ $(( $(date +%s) - hit )) -ge 50 ] && break
  /bin/sleep 0.5
done
/bin/sleep 3; echo "== USB"; cut -c1-500 "$LOG"
echo "== cameras"; system_profiler SPCameraDataType 2>/dev/null | grep -E "^    [^ ]|Model ID|Unique"
if [ -d "$CARD" ]; then
  echo "== card"; /bin/ls -la "$CARD" | grep -v -E "Spotlight|fseventsd"; diskutil info "$CARD" | grep Protocol
  find "$CARD" -maxdepth 1 -type f \( -iname '*.bin' -o -iname '*.txt' \) -exec /bin/cp -X {} "$OUT/" \;
fi
/bin/ls -la "$OUT"
