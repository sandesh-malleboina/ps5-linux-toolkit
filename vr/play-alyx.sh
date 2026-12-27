#!/usr/bin/env bash
# Desktop icon "Play Half-Life Alyx (Quest)": checks, then starts the VR link to the Quest and the game.
# Everything it has to say appears as a dialog or a notification, not in a terminal.
T="Half-Life: Alyx"
ADB="$HOME/Desktop/vr/SideQuest-1.4.2/resources/platform-tools/adb"
export ANDROID_SERIAL=QUEST_SERIAL

if pgrep -u "$USER" -x hlvr.exe >/dev/null; then
  kdialog --title "$T" --msgbox "The game is already running. Put the headset on."; exit 0
fi
if pgrep -u "$USER" -x llama-server >/dev/null; then
  kdialog --title "$T" --warningyesno "The AI model is running and uses the memory the game needs.\n\nStop the model now and start the game?" || exit 0
  "$HOME/.local/bin/ai" off >/dev/null 2>&1
fi
"$ADB" start-server >/dev/null 2>&1
if ! "$ADB" get-state >/dev/null 2>&1; then
  kdialog --title "$T" --sorry "The Quest headset was not found on the USB cable.\n\nPlug it into the PS5, switch it on, and accept \"Allow USB debugging\" inside the headset if it asks. Then use this icon again."
  exit 1
fi
# 1. the VR link first. The game must NOT start before the headset is connected: started against a sleeping
#    headset, the VR bridge crashes ("xrizer has crashed", seen 2026-12-27).
out=$("$HOME/quest-vr/start-quest-vr.sh" 2>&1); rc=$?
if [ $rc -ne 0 ]; then kdialog --title "$T" --error "The VR link could not be started:\n\n$out"; exit 1; fi
"$ADB" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
LOG="$HOME/quest-vr/wivrn-server.log"
kdialog --title "$T" --passivepopup "Put the headset on now.\nThe game starts by itself as soon as the headset is connected." 30 &
ok=0; for i in $(seq 1 90); do grep -aq 'Client connected' "$LOG" 2>/dev/null && { ok=1; break; }; sleep 2
  # the headset's home screen sometimes swallows the first start of the link app: ask again every 10 s
  [ $((i % 5)) = 0 ] && "$ADB" shell 'input keyevent KEYCODE_WAKEUP; am start -a android.intent.action.VIEW -d "wivrn+tcp://localhost" org.meumeu.wivrn.github' >/dev/null 2>&1
done
if [ $ok = 0 ]; then
  "$HOME/quest-vr/stop-quest-vr.sh" >/dev/null 2>&1
  kdialog --title "$T" --sorry "The headset did not connect within three minutes, so the game was not started.\n\nPut the headset on first (it has to be awake), then use this icon again."
  exit 1
fi
sleep 5
# 2. now the game
setsid -f steam "steam://rungameid/11976034589987569664" >/dev/null 2>&1
for i in $(seq 1 60); do pgrep -u "$USER" -x hlvr.exe >/dev/null && break; sleep 2; done
if pgrep -u "$USER" -x hlvr.exe >/dev/null; then
  kdialog --title "$T" --passivepopup "The game is starting in the headset. When you are done, use the \"Stop VR\" icon." 15
else
  kdialog --title "$T" --sorry "The headset is connected, but the game did not start within two minutes.\nOpen Steam and look for a message there, then use this icon again."
fi
