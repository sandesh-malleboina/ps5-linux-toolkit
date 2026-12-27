#!/usr/bin/env python3
"""Record WHEN the wireless keyboard/mouse receivers deliver events - never WHAT was typed.

Key codes and scan codes are discarded before anything is written, so the log cannot be
turned back into text. Kept: kernel timestamp, receiver, event class (key/move/sync), and
for pointer motion the axis and distance. Also samples disk traffic on the USB 3 SSD so
report gaps can be compared against SSD activity.
usage: input-timing-capture.py OUTFILE [SECONDS]
"""
import glob, os, select, struct, sys, time
out, secs = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 900
EV = struct.Struct('llHHi')          # struct input_event on x86_64
EV_SYN, EV_KEY, EV_REL, EV_MSC = 0, 1, 2, 4
devs = {}
for path in sorted(glob.glob('/dev/input/event*')):
    n = os.path.basename(path)
    try:
        name = open(f'/sys/class/input/{n}/device/name').read().strip()
        phys = open(f'/sys/class/input/{n}/device/phys').read().strip()
    except OSError:
        continue
    if 'Wireless Receiver' not in name:
        continue
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    except OSError as e:
        print('skip', path, e, file=sys.stderr); continue
    devs[fd] = (n, name, phys)
def disk():
    for line in open('/proc/diskstats'):
        f = line.split()
        if f[2] == 'sda':
            return int(f[5]) + int(f[9])      # sectors read + written
    return 0
with open(out, 'w', buffering=1) as o:
    for fd, (n, name, phys) in devs.items():
        o.write(f'H,{n},{name},{phys}\n')
    end, next_disk = time.time() + secs, 0.0
    while time.time() < end:
        r, _, _ = select.select(list(devs), [], [], 0.25)
        now = time.time()
        if now >= next_disk:
            o.write(f'D,{now:.3f},{disk()}\n'); next_disk = now + 0.5
        for fd in r:
            try:
                data = os.read(fd, EV.size * 64)
            except OSError:
                continue
            for i in range(0, len(data) - EV.size + 1, EV.size):
                s, us, typ, code, val = EV.unpack_from(data, i)
                t = f'{s}.{us:06d}'
                n = devs[fd][0]
                if typ == EV_REL:
                    o.write(f'R,{t},{n},{code},{val}\n')
                elif typ == EV_KEY:
                    o.write(f'K,{t},{n},{"btn" if code >= 0x110 and code < 0x160 else "key"},{val}\n')   # no key code
                elif typ == EV_SYN:
                    o.write(f'S,{t},{n}\n')
                # EV_MSC (scan codes) and everything else: dropped
