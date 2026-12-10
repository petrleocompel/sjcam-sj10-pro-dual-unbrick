#!/usr/bin/env python3
"""cam_telnet.py IP 'command' ... - run shell commands on the camera's Linux side over telnet.

The firmware's telnet server has a root login without a password. The tool waits only about three
seconds for the output of each command: start anything longer in the background on the camera
(`... > /tmp/out.txt 2>&1 &`) and read the result with a second call.
"""
import socket, sys, time, re
ip = sys.argv[1]; cmds = sys.argv[2:]
s = socket.create_connection((ip, 23), timeout=8); s.settimeout(2)
def rd(t=1.5):
    buf = b''; end = time.time() + t
    while time.time() < end:
        try:
            d = s.recv(4096)
            if not d: break
            # telnet option negotiation: refuse everything
            out = b''; i = 0; clean = b''
            while i < len(d):
                if d[i] == 255 and i + 2 < len(d) and d[i+1] in (251, 252, 253, 254):
                    out += bytes([255, 254 if d[i+1] in (251, 252) else 252, d[i+2]]); i += 3
                else: clean += d[i:i+1]; i += 1
            if out: s.sendall(out)
            buf += clean
        except socket.timeout: break
    return buf.decode('latin1')
banner = rd(2)
if 'login' in banner.lower():
    s.sendall(b'root\n'); banner += rd(2)
for c in cmds:
    s.sendall(c.encode() + b'\n'); print('$', c); print(re.sub(r'\r', '', rd(3)).split('\n', 1)[-1].rstrip().rsplit('\n', 1)[0])
s.close()
