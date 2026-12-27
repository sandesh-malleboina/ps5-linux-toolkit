#!/usr/bin/env python3
# shake.py FILE.snoop LABEL - audio delivery pauses while the mouse is moving vs still (from a btmon recording)
import sys,re,subprocess,bisect
out=subprocess.run(['btmon','-r',sys.argv[1]],capture_output=True,text=True,errors='ignore').stdout
done=[]; rx=[]
for line in out.splitlines():
    m=re.search(r"\[hci0\] (\d+\.\d+)",line)
    if not m: continue
    t=float(m.group(1))
    if "Number of Completed Packets" in line: done.append(t)
    elif line.startswith("> ACL:"): rx.append(t)
if len(done)<10: print("[%s] no audio packets recorded" % sys.argv[2]); sys.exit()
g=[(done[i+1]-done[i],done[i]) for i in range(len(done)-1)]
dur=done[-1]-done[0]; act=idle=pa=pi=0; la=li=0.0
for s in range(int(dur)):
    a=done[0]+s; n=bisect.bisect(rx,a+1)-bisect.bisect(rx,a)
    ps=[x for x,b in g if a<=b<a+1]
    p=sum(1 for x in ps if x>0.045); lost=sum(x-0.024 for x in ps if x>0.045)
    if n>25: act+=1; pa+=p; la+=lost
    else: idle+=1; pi+=p; li+=lost
mv=[bisect.bisect(rx,done[0]+s+1)-bisect.bisect(rx,done[0]+s) for s in range(int(dur))]
print("[%s] mouse moving %d s (up to %d packets a second): %.1f pauses a second, longest pause %.0f ms | mouse still %d s: %.1f pauses a second" % (sys.argv[2],act,max(mv) if mv else 0,pa/max(act,1),max((x for x,b in g),default=0)*1000,idle,pi/max(idle,1)))
