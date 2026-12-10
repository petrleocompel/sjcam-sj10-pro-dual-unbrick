#!/bin/bash
# push_script.sh CAMERA_IP MY_IP FILE [restart]
# Replaces ipcam.sh on the card of a running camera over the network (needs telnet, i.e. DIAG=yes or
# no TELNET=no in ipcam.conf). The file is served once over HTTP from this computer (MY_IP is this
# computer's address on the camera's network), fetched by the camera with wget, compared by MD5 and
# only then copied to the card. With "restart" the running script is stopped and the new one started;
# WiFi is re-joined, so the camera is off the network for 20-50 s.
# autoexec.ash cannot be replaced this way: the camera refuses to overwrite it while it runs.
set -e
CAM="$1"; ME="$2"; F="$3"; D=$(cd "$(dirname "$0")" && pwd)
[ -f "$F" ] || { echo "usage: $0 CAMERA_IP MY_IP FILE [restart]"; exit 1; }
sh -n "$F"
T=$(mktemp -d); cp "$F" "$T/ipcam.sh"
if command -v md5 >/dev/null; then SUM=$(md5 -q "$T/ipcam.sh"); else SUM=$(md5sum "$T/ipcam.sh" | cut -d' ' -f1); fi
(cd "$T" && exec python3 -I -m http.server 8765 --bind "$ME") >/dev/null 2>&1 &
SRV=$!; trap 'kill $SRV 2>/dev/null; wait $SRV 2>/dev/null; rm -rf "$T"' EXIT
sleep 1
GOT=$(python3 -I "$D/cam_telnet.py" "$CAM" "cd /tmp; rm -f n_ipcam.sh; wget -q -O n_ipcam.sh http://$ME:8765/ipcam.sh; md5sum n_ipcam.sh" | grep -o '^[0-9a-f]\{32\}' | tail -1)
[ "$GOT" = "$SUM" ] || { echo "checksum on the camera differs ($GOT, expected $SUM); nothing changed"; exit 2; }
python3 -I "$D/cam_telnet.py" "$CAM" 'cp /tmp/n_ipcam.sh /tmp/SD0/ipcam.sh; sync; md5sum /tmp/SD0/ipcam.sh' | tail -1
if [ "$4" = "restart" ]; then
  python3 -I "$D/cam_telnet.py" "$CAM" '(sleep 2; for p in `ps | grep "ipcam.sh" | grep -v grep | cut -c1-5`; do kill $p; done; rm -f /tmp/ipcam.started; sh /tmp/SD0/ipcam.sh) > /dev/null 2>&1 &' >/dev/null
  echo "restarted; the camera re-joins the network now"
fi
