#!/usr/bin/env bash
# Put back the previous kernel saved on the boot partition (bzImage.old / initrd.img.old).
# If Linux no longer boots at all: plug the USB SSD into any PC, open the small FAT "boot"
# partition, delete bzImage and initrd.img, and rename the two .old files to those names.
set -euo pipefail
sudo_() { sudo "$@"; }
[ -f /boot/efi/bzImage.old ] || { echo "no /boot/efi/bzImage.old to roll back to" >&2; exit 1; }
sudo_ cp /boot/efi/bzImage.old /boot/efi/bzImage
sudo_ cp /boot/efi/initrd.img.old /boot/efi/initrd.img
B=$(ls -d "$HOME"/ps5-linux/backup/kernel-* 2>/dev/null | tail -1)
if [ -n "$B" ] && [ -f "$B/modules-7.3.3.tar.zst" ] && [ "${1:-}" = "--modules" ]; then
	sudo_ tar -C /usr/lib/modules --zstd -xf "$B/modules-7.3.3.tar.zst"
	echo "modules restored from $B"
fi
sync; echo "Previous kernel restored on the boot partition. Add --modules to also restore its module tree (needed if it was a different build)."
