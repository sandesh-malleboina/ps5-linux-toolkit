#!/bin/bash
# root. Attach the official PS5 Bazzite image READ-ONLY on fixed loop devices and mount it under /run/ps5-official.
# Explicit loop device names are used on purpose: asking for a free one goes through /dev/loop-control,
# which blocks forever on a kernel with a stuck misc lock.
#   mount-official.sh          attach + mount
#   mount-official.sh -u       unmount + detach
set -euo pipefail
IMG=/var/home/ps5/ps5-linux/bazzite/official/ps5-bazzite.img
M=/run/ps5-official
if [ "${1:-}" = "-u" ]; then
	umount "$M/root" 2>/dev/null || true; umount "$M/boot" 2>/dev/null || true
	losetup -d /dev/loop5 2>/dev/null || true; losetup -d /dev/loop6 2>/dev/null || true
	echo "detached"; exit 0
fi
mkdir -p "$M/root" "$M/boot"
mountpoint -q "$M/root" || {
	losetup -r -o $((1024000*512)) --sizelimit $((48125952*512)) /dev/loop5 "$IMG"
	mount -o ro,noload /dev/loop5 "$M/root"
}
mountpoint -q "$M/boot" || {
	losetup -r -o $((2048*512)) --sizelimit $((1021952*512)) /dev/loop6 "$IMG"
	mount -o ro /dev/loop6 "$M/boot"
}
findmnt -no SOURCE,FSTYPE,OPTIONS "$M/root"; findmnt -no SOURCE,FSTYPE,OPTIONS "$M/boot"
