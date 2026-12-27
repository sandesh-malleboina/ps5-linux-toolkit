#!/usr/bin/env bash
# stall.sh LABEL [SECONDS] - record the Bluetooth radio for N seconds while audio plays and report how evenly
# the audio packets leave the PS5 (host side) and how evenly the chip reports them delivered (radio side).
L=$1; N=${2:-20}; S=/tmp/claude-1000/s/825023993484/scratchpad; f=$S/bt-$L.snoop
sudo sh -c "timeout $N btmon -w $f >/dev/null 2>&1; chmod 644 $f"
btmon -r $f 2>/dev/null | python3 -I -c '
import sys,re
lab=sys.argv[1]; tx=[]; done=[]; nbytes=0; other={}
for line in sys.stdin:
    m=re.search(r"\[hci0\] (\d+\.\d+)",line)
    if not m: continue
    t=float(m.group(1))
    if line.startswith("< ACL:"):
        d=re.search(r"dlen (\d+)",line); n=int(d.group(1)) if d else 0
        if n>300: tx.append(t); nbytes+=n
    elif "Number of Completed Packets" in line: done.append(t)
    elif line.startswith("> HCI Event") or line.startswith("< HCI Command"):
        k=line.split(":")[1].split("(")[0].strip()[:34]; other[k]=other.get(k,0)+1
def stats(ts):
    g=[b-a for a,b in zip(ts,ts[1:])]
    if not g: return "none"
    g2=sorted(g); med=g2[len(g2)//2]
    return "median gap %.0f ms, gaps >60 ms: %d, >120 ms: %d, longest %.0f ms" % (med*1000, sum(x>0.06 for x in g), sum(x>0.12 for x in g), max(g)*1000)
dur=(tx[-1]-tx[0]) if len(tx)>1 else 0
print("[%s] %.0f s, %d audio packets, %.0f kbit/s" % (lab,dur,len(tx),nbytes*8/dur/1000 if dur else 0))
print("   leaving the PS5 : "+stats(tx))
print("   delivered (chip): "+stats(done))
print("   other radio events:", {k:v for k,v in sorted(other.items(),key=lambda x:-x[1])[:6]})' "$L"
