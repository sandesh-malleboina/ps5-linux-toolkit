#!/usr/bin/env bash
# PC-VR on the Quest 3 over the USB cable, using WiVRn (no SteamVR, no Wi-Fi streaming).
#
#   ~/quest-vr/start-quest-vr.sh          start WiVRn and connect the headset
#   ~/quest-vr/start-quest-vr.sh earth    ...and launch Google Earth VR
#   ~/quest-vr/start-quest-vr.sh alyx     ...and launch Half-Life: Alyx (non-Steam shortcut)
#
# Why this setup: on this machine (PS5 APU, Mesa) hardware HEVC encoding is broken and the
# PC's Wi-Fi is too weak for video, so we stream H.264 (VAAPI) through adb's USB tunnel.
set -u

ADB="$HOME/Desktop/vr/SideQuest-1.4.2/resources/platform-tools/adb"
export ANDROID_SERIAL=QUEST_SERIAL   # the Quest 3 (other adb devices, e.g. a watch, may be connected too)
command -v adb >/dev/null 2>&1 && ADB=adb
PKG=org.meumeu.wivrn.github          # WiVRn client from the GitHub release (must match server version)
LOG="$HOME/quest-vr/wivrn-server.log"

"$ADB" start-server >/dev/null 2>&1
if ! "$ADB" get-state >/dev/null 2>&1; then
	echo "Quest not found over USB. Plug it in, put it on, and accept 'Allow USB debugging'." >&2
	exit 1
fi

# Maximum performance while in VR: CPU boost (3.5 GHz), GPU clock pinned at 2.23 GHz, strong fan curve.
# (ps5-perf is installed by ~/ps5-linux; the sudo rule lets this one script run without a password.)
sudo -n /usr/local/sbin/ps5-perf vr-on 2>/dev/null || echo "note: ps5-perf vr-on failed (performance profile not applied)"

# SteamVR must not be running: it would grab the OpenVR runtime path away from WiVRn.
if pgrep -x vrserver >/dev/null || pgrep -x vrmonitor >/dev/null; then
	echo "Stopping SteamVR (it conflicts with WiVRn)..."
	pkill -x vrmonitor; pkill -x vrserver; pkill -x vrcompositor
	sleep 3
fi

if ! pgrep -x wivrn-server >/dev/null; then
	echo "Starting WiVRn server..."
	setsid nohup flatpak run --command=wivrn-server io.github.wivrn.wivrn >"$LOG" 2>&1 &
	sleep 5
fi

"$ADB" reverse tcp:9757 tcp:9757 >/dev/null
"$ADB" shell am start -a android.intent.action.VIEW -d "wivrn+tcp://localhost" "$PKG" >/dev/null
echo "WiVRn is connecting. Put the headset on - you should see 'Connected' with your games."

if [ "${1:-}" = "earth" ]; then
	sleep 8
	echo "Launching Google Earth VR..."
	steam steam://rungameid/348250 >/dev/null 2>&1 &
fi
if [ "${1:-}" = "alyx" ]; then
	sleep 8
	echo "Launching Half-Life: Alyx..."
	steam "steam://rungameid/11976034589987569664" >/dev/null 2>&1 &
fi
