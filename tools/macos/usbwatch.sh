#!/bin/bash
# usbwatch.sh LOGFILE
# Logs every change in the list of USB devices. Ends SETTLE seconds (default 20) after a new device
# appeared, or after 20 minutes, and prints the log. Useful for seeing what the camera enumerates as
# after a boot. Read-only: it only inspects the I/O registry. macOS only.
LOG="$1"; [ -n "$LOG" ] || { echo "usage: usbwatch.sh LOGFILE" >&2; exit 2; }
: > "$LOG"
snap() { ioreg -r -c IOUSBHostDevice -l -w0 | grep -E '"USB Product Name"|"USB Vendor Name"|"idVendor"|"idProduct"|"bDeviceClass"' | tr -s ' ' | tr '\n' ';'; }
end=$(( $(date +%s) + 1200 )); prev="$(snap)"; echo "$(date +%T) START ${prev:-(none)}" >> "$LOG"; hit=0
while [ "$(date +%s)" -lt "$end" ]; do
  cur="$(snap)"
  if [ "$cur" != "$prev" ]; then
    echo "$(date +%T) ${cur:-(none)}" >> "$LOG"; prev="$cur"
    if [ -n "$cur" ]; then hit=$(date +%s); else hit=0; fi
  fi
  if [ "$hit" -gt 0 ] && [ $(( $(date +%s) - hit )) -ge ${SETTLE:-20} ]; then
    ioreg -r -c IOUSBHostDevice -l -w0 | grep -E '"USB Product Name"|"idVendor"|"idProduct"|"bInterfaceClass"|"bInterfaceSubClass"|"bNumConfigurations"' >> "$LOG"
    echo "END: new device" >> "$LOG"; /bin/cat "$LOG"; exit 0
  fi
  /bin/sleep 0.5
done
echo "END: 20 minutes without a new device" >> "$LOG"; /bin/cat "$LOG"
