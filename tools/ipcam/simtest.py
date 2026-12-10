#!/usr/bin/env python3
"""simtest.py IP - test the WiFi recovery of sdcard/ip-camera/ipcam.sh on a running camera.

Creates /tmp/ipcam.test_dead on the camera (over telnet). The script's watchdog then treats the WiFi
chip as crashed and runs its recovery. The outage is measured with ping. This exercises the recovery
on a HEALTHY chip only; a chip whose firmware has really crashed behaves differently
(docs/ip-camera.md).
"""
import subprocess, sys, time, os, platform
ip = sys.argv[1]; d = os.path.dirname(os.path.abspath(__file__))
ping = ['ping', '-c', '1', '-t', '1', ip] if platform.system() == 'Darwin' else ['ping', '-c', '1', '-W', '1', ip]
subprocess.run([sys.executable, '-I', d + '/cam_telnet.py', ip, 'touch /tmp/ipcam.test_dead'], capture_output=True)
t0 = time.time(); down = None; ok = 0
while time.time() - t0 < 150:
    r = subprocess.run(ping, capture_output=True).returncode == 0
    now = time.time() - t0
    if not r:
        ok = 0
        if down is None: down = now
    elif down is not None:
        ok += 1
        if ok >= 3: print('outage %.0f s (from %.0f s to %.0f s after the trigger)' % (now - 2 - down, down, now - 2)); sys.exit(0)
    time.sleep(1)
print('not back within 150 s' if down is not None else 'no outage'); sys.exit(1)
