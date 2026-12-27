#!/usr/bin/env bash
# alyx-rate-test.sh HZ  - force the headset's refresh rate, start link + Alyx, measure the intro spawn at fidelity level 3
HZ=$1; ADB=/var/home/ps5/Desktop/vr/SideQuest-1.4.2/resources/platform-tools/adb; export ANDROID_SERIAL=QUEST_SERIAL
C=/var/home/ps5/ps5-linux/bin/hla-con
B=/var/home/ps5/ps5-linux/vrbench/run-$(date +%Y%m%d-%H%M)-${HZ}hz; mkdir -p $B; echo $B > /var/home/ps5/ps5-linux/vrbench/CURRENT
KEEP_SINK=$(pactl get-default-sink 2>/dev/null | grep -v -e wivrn -e auto_null)
(sudo -n /usr/local/sbin/ps5-perf vr-on 2>/dev/null || sudo /usr/local/sbin/ps5-perf vr-on) >/dev/null 2>&1
[ "$HZ" = asis ] && $ADB shell "am force-stop org.meumeu.wivrn.github; setprop debug.oculus.refreshRate \"\"" || $ADB shell "am force-stop org.meumeu.wivrn.github; setprop debug.oculus.refreshRate $HZ"
(setsid nohup bash -c "flatpak run --env=XRT_COMPOSITOR_LOG=debug --command=wivrn-server io.github.wivrn.wivrn 2>&1 | /var/home/ps5/ps5-linux/bin/ts-lines > $B/wivrn-server.log" >/dev/null 2>&1 &); sleep 6
$ADB reverse tcp:9757 tcp:9757 >/dev/null
$ADB shell 'input keyevent KEYCODE_WAKEUP; am broadcast -a com.oculus.vrpowermanager.prox_close >/dev/null; setprop debug.oculus.guardian_pause 1; am start -a android.intent.action.VIEW -d "wivrn+tcp://localhost" org.meumeu.wivrn.github >/dev/null'
for i in $(seq 1 30); do grep -aq 'Client connected' $B/wivrn-server.log && break; sleep 2
  [ $((i % 5)) = 0 ] && $ADB shell 'input keyevent KEYCODE_WAKEUP; am broadcast -a com.oculus.vrpowermanager.prox_close >/dev/null; am start -a android.intent.action.VIEW -d "wivrn+tcp://localhost" org.meumeu.wivrn.github >/dev/null'   # the first start is sometimes swallowed by the headset's home screen
done
grep -aq 'Client connected' $B/wivrn-server.log || { echo "headset did not connect"; exit 1; }
# keep the user's music where it was: the link adds its own sound output and may become the default
[ -n "$KEEP_SINK" ] && { sleep 2; pactl set-default-sink "$KEEP_SINK" 2>/dev/null; for i in $(pactl list short sink-inputs 2>/dev/null | awk '{print $1}'); do pactl move-sink-input $i "$KEEP_SINK" 2>/dev/null; done; }
(setsid nohup /var/home/ps5/ps5-linux/bin/vrbench-sensors $B/sensors.csv >/dev/null 2>&1 &)
sleep 5; (setsid nohup steam "steam://rungameid/11976034589987569664" >/dev/null 2>&1 &)
for i in $(seq 1 60); do sleep 4; $C -w 1 'echo ready' 2>/dev/null | grep -q ready && break; done
sleep 30; $C -w 1 'log_verbosity VR off' 'cl_showfps 1' >/dev/null 2>&1
$C -w 1 'map a1_intro_world' >/dev/null; sleep 50; $C -w 1 'unpause' >/dev/null
for i in $(seq 1 30); do sleep 5; Z=$($C -w 1 'getpos' 2>/dev/null | grep -a setpos | tail -1 | awk '{print int($4)}'); [ "$Z" = "216" ] && break; done
sleep 8; $C -w 1 'cl_showfps 1' >/dev/null
echo "headset display during the stream: $($ADB shell "dumpsys SurfaceFlinger 2>/dev/null | grep -oE 'activeMode=[0-9.]+ Hz' | head -1")"
/var/home/ps5/ps5-linux/bin/vrbench-measure spawn-${LEVEL:-level3}-${HZ}hz 48 2>&1 | grep -aE 'frames:|gpu busy|avg .* min|vr_fidelity_level =|warnings' | cut -c1-170
$C -w 1 'quit' >/dev/null 2>&1; for i in $(seq 1 15); do pgrep -x hlvr.exe >/dev/null || break; sleep 2; done
pkill -f "vrbench-sensors $B/sensors.csv"; /var/home/ps5/quest-vr/stop-quest-vr.sh >/dev/null 2>&1
