#!/usr/bin/env python3
"""Small raw Bluetooth-chip helper (run as root).
   hci.py handles            list links (from the kernel's debug view is not available, so: via Read commands)
   hci.py role HANDLE        ask who leads the classic link (0 = this PS5 leads, 1 = the other side leads)
   hci.py switch ADDR ROLE   ask for a role switch on a classic link (ROLE 0 = PS5 leads)
   hci.py leupdate HANDLE MIN MAX [LATENCY] [TIMEOUT]   set a Bluetooth-LE link's interval (units of 1.25 ms)
   hci.py policy HANDLE BITS set classic link policy (1 = role switch allowed, 4 = sniff allowed)"""
import socket, struct, sys, time
s = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_RAW, socket.BTPROTO_HCI); s.bind((0,))
s.setsockopt(0, 2, struct.pack("<IIIHxx", 1 << 4, 0xffffffff, 0xffffffff, 0))     # events only, all events
def cmd(ogf, ocf, params=b"", wait=2.0, want=(0x0e, 0x0f)):
    op = (ogf << 10) | ocf
    s.send(struct.pack("<BHB", 1, op, len(params)) + params)
    s.settimeout(0.3); end = time.time() + wait; out = []
    while time.time() < end:
        try: d = s.recv(260)
        except socket.timeout: continue
        if d[0] != 4: continue
        ev = d[1]
        if ev == 0x0e and struct.unpack("<H", d[4:6])[0] == op: out.append(("complete", d[6:])); break
        if ev == 0x0f and struct.unpack("<H", d[5:7])[0] == op: out.append(("status", d[3:4]))
        elif ev in (0x12, 0x3e, 0x14, 0x1b): out.append((hex(ev), d[3:]))
    return out
a = sys.argv[1:]
if a[0] == "role":
    r = cmd(0x02, 0x0009, struct.pack("<H", int(a[1])))
    for k, v in r:
        if k == "complete": print("status %d, role %d (%s)" % (v[0], v[3], "this PS5 leads the link" if v[3] == 0 else "the other device leads the link"))
elif a[0] == "switch":
    addr = bytes(reversed(bytes.fromhex(a[1].replace(":", ""))))
    for k, v in cmd(0x02, 0x000b, addr + bytes([int(a[2])]), wait=4.0): print(k, v.hex())
elif a[0] == "leupdate":
    h, mn, mx = int(a[1]), int(a[2]), int(a[3]); lat = int(a[4]) if len(a) > 4 else 0; to = int(a[5]) if len(a) > 5 else 300
    for k, v in cmd(0x08, 0x0013, struct.pack("<HHHHHHH", h, mn, mx, lat, to, 0, 0), wait=4.0): print(k, v.hex())
elif a[0] == "policy":
    for k, v in cmd(0x02, 0x000d, struct.pack("<HH", int(a[1]), int(a[2]))): print(k, v.hex())
if a[0] == "pkttype":       # hci.py pkttype HANDLE HEXMASK - which packet lengths the classic link may use
    for k, v in cmd(0x01, 0x000f, struct.pack("<HH", int(a[1]), int(a[2], 16)), wait=4.0, want=(0x0f,)): print(k, v.hex())
