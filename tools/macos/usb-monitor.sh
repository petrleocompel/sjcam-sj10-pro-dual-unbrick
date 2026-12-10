#!/bin/bash
# usb-monitor.sh - watch the USB bus and announce every new device aloud.
# Made for getting into the boot-ROM USB mode: keep it running while you short the contacts and plug
# the cable in; it tells you the moment an Ambarella device (vendor 4255) shows up, so you know when
# to release the clip. Read-only: it only inspects the I/O registry. macOS only. Stop with Ctrl+C.
list() {
  ioreg -p IOUSB -w0 -l 2>/dev/null | awk -F'= ' '
    /"idVendor"/          {v=$2}
    /"idProduct"/         {p=$2}
    /"USB Product Name"/  {n=$2}
    /^[ |]*}[ ]*$/        {if (v != "") printf "%04x:%04x %s\n", v, p, n; v=""; p=""; n=""}'
}
echo "Watching USB. Short the contacts and plug the cable in now. Stop with Ctrl+C."
echo "Connected right now:"; cur=$(list); echo "${cur:-  (nothing)}"; echo "-----"
prev="$cur"; amba=0
while true; do
  cur=$(list)
  if [ "$cur" != "$prev" ]; then
    echo "$(date +%H:%M:%S) change:"; echo "${cur:-  (nothing)}"; echo "-----"
    if echo "$cur" | grep -q '^4255:'; then
      [ $amba = 0 ] && { amba=1; echo ">>> AMBARELLA FOUND - you can release the clip, leave the cable plugged in <<<"; say "Ambarella found" 2>/dev/null; }
    else
      amba=0
      [ -n "$cur" ] && [ ${#cur} -gt ${#prev} ] && afplay /System/Library/Sounds/Tink.aiff 2>/dev/null
    fi
    prev="$cur"
  fi
  /bin/sleep 0.3
done
