#!/bin/bash
# wait_recovery.sh OUTDIR IP [MINUTES] - wait until the camera's ipcam.log gains another
# "WiFi recovery" entry, i.e. until the WiFi chip has crashed and the script has dealt with it.
# The log is read through the camera's web server (http://IP/DCIM/ is the card), so the camera must
# run with DIAG=yes or WEB=yes. Ends when a new recovery has finished, when the camera has not
# answered for 6 minutes (exit 2), or after MINUTES (default 100).
O="$1"; IP="$2"; MAXMIN="${3:-100}"; mkdir -p "$O"
base=$(curl -s -m 20 "http://$IP/DCIM/ipcam.log" | grep -c "WiFi recovery, attempt")
echo "$(date +%T) recoveries so far: $base"; miss=0
for i in $(seq 1 $((MAXMIN*2))); do
  sleep 30
  if curl -s -m 20 -o "$O/ipcam.log.tmp" "http://$IP/DCIM/ipcam.log" && [ -s "$O/ipcam.log.tmp" ]; then
    miss=0; mv "$O/ipcam.log.tmp" "$O/ipcam.log"
    c=$(grep -c "WiFi recovery, attempt" "$O/ipcam.log")
    if [ "$c" -gt "$base" ] && grep "^==" "$O/ipcam.log" | tail -1 | grep -q -E "recovered|recovery failed"; then
      echo "$(date +%T) new recovery in the log"; grep "^==" "$O/ipcam.log" | tail -8; exit 0
    fi
  else
    miss=$((miss+1)); echo "$(date +%T) no answer ($miss)"
    [ $miss -ge 12 ] && { echo "$(date +%T) the camera has not answered for 6 minutes"; exit 2; }
  fi
done
echo "$(date +%T) time is up, no crash"; exit 0
