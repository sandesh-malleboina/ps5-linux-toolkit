#!/usr/bin/env bash
# pauses.sh LABEL [SECONDS] - count pauses in delivery to the speaker while audio plays
L=$1; N=${2:-30}; S=/tmp/claude-1000/s/825023993484/scratchpad; f=$S/bt-$L.snoop
sudo sh -c "timeout $N btmon -w $f >/dev/null 2>&1; chmod 644 $f"
btmon -r $f 2>/dev/null | python3 -I -c '
import sys,re
done=[]
for line in sys.stdin:
    if "Number of Completed Packets" in line:
        m=re.search(r"\[hci0\] (\d+\.\d+)",line)
        if m: done.append(float(m.group(1)))
g=[b-a for a,b in zip(done,done[1:])]
dur=done[-1]-done[0] if len(done)>1 else 0
if not g: print("[%s] no audio packets seen" % sys.argv[1]); sys.exit()
print("[%s] %.0f s: pauses over 45 ms: %d (%.1f a second) | over 60 ms: %d | over 100 ms: %d | longest %.0f ms" % (sys.argv[1],dur,sum(x>0.045 for x in g),sum(x>0.045 for x in g)/dur,sum(x>0.06 for x in g),sum(x>0.1 for x in g),max(g)*1000))' "$L"
