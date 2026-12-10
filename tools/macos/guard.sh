#!/bin/bash
# guard.sh - run next to AmbaUSB while flashing.
# Logs which processes hold USB devices open and warns aloud as soon as anything other than AmbaUSB
# touches one. (The boot ROM stopped answering whenever another program accessed the camera.)
# Runs until AmbaUSB exits. Read-only: it only inspects the I/O registry. macOS only.
prev=""
while pgrep -f 'MacOS/AmbaUSB' >/dev/null; do
  cur=$(ioreg -r -c IOUSBHostDevice -l -w0 2>/dev/null | grep -E '^\+-o |IOUserClientCreator' | sed -E 's/ *<class.*//; s/^[ |]*//' | tr '\n' ' ')
  if [ "$cur" != "$prev" ]; then
    echo "$(date +%H:%M:%S) ${cur:-(no usb devices)}"
    if echo "$cur" | grep -q 'IOUserClientCreator' && echo "$cur" | grep -oE 'pid [0-9]+, [^"]+' | grep -qv 'AmbaUSB'; then
      echo "$(date +%H:%M:%S) WARNING foreign process on USB device"; say 'Warning, another program is touching the camera' &
    fi
    prev="$cur"
  fi
  /bin/sleep 0.2
done
echo "$(date +%H:%M:%S) AmbaUSB closed, guard exiting"
