#!/usr/bin/env bash
# Stop the WiVRn session and put the headset back to its normal behaviour.
ADB="$HOME/Desktop/vr/SideQuest-1.4.2/resources/platform-tools/adb"
export ANDROID_SERIAL=QUEST_SERIAL   # the Quest 3 (other adb devices, e.g. a watch, may be connected too)
command -v adb >/dev/null 2>&1 && ADB=adb

flatpak run --command=wivrnctl io.github.wivrn.wivrn stop-server 2>/dev/null
"$ADB" shell am force-stop org.meumeu.wivrn.github 2>/dev/null
"$ADB" reverse --remove tcp:9757 2>/dev/null
# Re-enable the Guardian boundary and the proximity sensor (both were overridden while debugging).
"$ADB" shell setprop debug.oculus.guardian_pause 0 2>/dev/null
"$ADB" shell am broadcast -a com.oculus.vrpowermanager.automation_disable >/dev/null 2>&1
echo "WiVRn stopped; headset boundary and sleep sensor restored."
# Back to the normal profile: GPU scales on demand, stock fan curve (CPU boost stays on).
sudo -n /usr/local/sbin/ps5-perf vr-off 2>/dev/null
