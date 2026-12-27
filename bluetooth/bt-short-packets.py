#!/usr/bin/env python3
"""bt-short-packets: keep classic Bluetooth audio links on short (1- and 3-slot) radio packets.

Why (measured on this PS5, 2026-12-27): the built-in Marvell chip has one radio for the Bluetooth speaker and the
Bluetooth-LE mouse. With the default 5-slot audio packets, audio delivery paused 6.2 times a second while the mouse
moved (choppy sound); with 3-slot packets 1.4 times a second and the sound stays smooth. The setting belongs to a
connection, so this service re-applies it whenever a classic link comes up or the other side raises it again.
Undo: systemctl disable --now bt-short-packets
"""
import fcntl, socket, struct, sys, time
PKT_TYPES = 0x3c18          # DM1, DH1, DM3, DH3 and their 2/3 Mbit forms allowed; all 5-slot types forbidden
HCIGETCONNLIST = 0x800448d4
def log(*a): print(*a, flush=True)
def open_hci():
    s = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_RAW, socket.BTPROTO_HCI); s.bind((0,))
    s.setsockopt(0, 2, struct.pack("<IIIHxx", 1 << 4, 0xffffffff, 0xffffffff, 0))
    return s
def set_short(s, handle, why):
    s.send(struct.pack("<BHB", 1, (0x01 << 10) | 0x000f, 4) + struct.pack("<HH", handle, PKT_TYPES))
    log("link %d: asked for short packets (%s)" % (handle, why))
def existing_acl(s):
    buf = bytearray(struct.pack("<HH", 0, 16) + bytes(16 * 16))
    try: fcntl.ioctl(s.fileno(), HCIGETCONNLIST, buf, True)
    except OSError as e: log("could not list links:", e); return []
    n = struct.unpack_from("<H", buf, 2)[0]; out = []
    for i in range(n):
        handle, = struct.unpack_from("<H", buf, 4 + 16 * i); typ = buf[4 + 16 * i + 8]
        if typ == 1: out.append(handle)            # 1 = classic ACL link
    return out
def main():
    s = open_hci(); acl = set()
    for h in existing_acl(s): acl.add(h); set_short(s, h, "already connected at start")
    while True:
        d = s.recv(260)
        if len(d) < 3 or d[0] != 4: continue
        ev, p = d[1], d[3:]
        if ev == 0x03 and len(p) >= 11:              # Connection Complete: status, handle, addr(6), link type
            status, handle = p[0], struct.unpack_from("<H", p, 1)[0]
            if status == 0 and p[9] == 1:
                acl.add(handle); time.sleep(1.0); set_short(s, handle, "new connection")
        elif ev == 0x1b and len(p) >= 3:             # Max Slots Change: handle, slots
            handle, slots = struct.unpack_from("<H", p, 0)[0], p[2]
            if handle in acl and slots > 3:
                time.sleep(0.5); set_short(s, handle, "other side raised it to %d slots" % slots)
        elif ev == 0x05 and len(p) >= 3:             # Disconnection Complete
            acl.discard(struct.unpack_from("<H", p, 1)[0])
if __name__ == "__main__":
    while True:
        try: main()
        except Exception as e: log("restarting after:", e); time.sleep(5)
