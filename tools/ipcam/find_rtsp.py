#!/usr/bin/env python3
"""find_rtsp.py PREFIX [--exclude ip,ip] - list hosts in PREFIX.1-254 with an open RTSP port (554).

Example: find_rtsp.py 192.168.1     Prints the address and which of the ports 554 and 23 are open.
Only scan a network that is yours.
"""
import socket, sys, concurrent.futures as cf
prefix = sys.argv[1]; excl = set()
if '--exclude' in sys.argv: excl = set(sys.argv[sys.argv.index('--exclude') + 1].split(','))
def probe(ip):
    r = []
    for port in (554, 23):
        s = socket.socket(); s.settimeout(0.6)
        try:
            s.connect((ip, port)); r.append(port)
        except OSError: pass
        finally: s.close()
    return ip, r
with cf.ThreadPoolExecutor(128) as ex:
    for ip, r in ex.map(probe, ['%s.%d' % (prefix, i) for i in range(1, 255)]):
        if 554 in r and ip not in excl: print(ip, ','.join(map(str, r)))
