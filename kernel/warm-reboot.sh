#!/usr/bin/env bash
# Restart straight into the kernel on the boot partition WITHOUT going back to the PS5 menu
# (no jailbreak / payload needed). Same method as ps5-linux-tools' ps5-linux-warm-reboot.sh.
# If the screen stays black for more than ~2 minutes, hold the power button and boot the usual way.
set -euo pipefail
sudo_() { sudo "$@"; }
sudo_ kexec -l /boot/efi/bzImage --initrd=/boot/efi/initrd.img --append="$(cat /boot/efi/cmdline.txt)"
sudo_ systemctl kexec -i
