#!/usr/bin/env bash
# Desktop icon "Stop VR": closes the game if it is still open, stops the VR link, gives the headset its normal behaviour back.
pkill -u "$USER" -x hlvr.exe 2>/dev/null; sleep 2
"$HOME/quest-vr/stop-quest-vr.sh" >/dev/null 2>&1
kdialog --title "VR" --passivepopup "VR is stopped. The headset is back to normal." 8
