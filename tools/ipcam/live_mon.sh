#!/bin/bash
# live_mon.sh OUTDIR IP [MAXUPTIME] - watch a camera over telnet: every 20 s its uptime, power-save
# mode, link rate, signal and whether wpa_supplicant runs go to OUTDIR/live.log. Outages are reported.
# Ends when the camera's uptime reaches MAXUPTIME seconds (default 1500), with exit code 2 when the
# camera has not answered 20 times in a row, or, with STOP_ON_BACK=1, when it is back after an outage.
O="$1"; IP="$2"; MAX="${3:-1500}"; D=$(dirname "$0"); mkdir -p "$O"; L="$O/live.log"; miss=0; down=""
while true; do
  R=$(python3 -I "$D/cam_telnet.py" "$IP" 'echo U=`cut -d" " -f1 /proc/uptime` PM=`wl PM` RATE=`wl rate | tr " " "_"` RSSI=`wl rssi` W=`ps | grep -v grep | grep -c wpa_supplicant`' 2>/dev/null | grep '^U=' | tail -1)
  if [ -n "$R" ]; then
    echo "$(date +%T) $R" >> "$L"
    # one missing answer is just a lost query; an outage needs two
    if [ -n "$down" ] && [ $miss -ge 2 ]; then echo "$(date +%T) BACK after an outage since $down" | tee -a "$L"; [ -n "$STOP_ON_BACK" ] && exit 0; fi
    down=""; miss=0
    U=$(echo "$R" | sed -E 's/^U=([0-9]+).*/\1/')
    if [ "$U" -ge "$MAX" ] 2>/dev/null; then echo "$(date +%T) done, uptime $U"; tail -3 "$L"; exit 0; fi
  else
    miss=$((miss+1)); echo "$(date +%T) no answer ($miss)" >> "$L"
    [ -z "$down" ] && down=$(date +%T)
    if [ $miss -ge 20 ]; then echo "$(date +%T) the camera has not answered since $down"; exit 2; fi
  fi
  sleep 20
done
