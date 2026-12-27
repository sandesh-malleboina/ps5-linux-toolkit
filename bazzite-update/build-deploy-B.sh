#!/bin/bash
# root. Stage B: package adjustments INSIDE the new tree (chroot). Usage: build-deploy-B.sh prepare|run '<command>'|cleanup
set -euo pipefail
N=45.20261221; D=/ps5-deploy/$N; R=$D/chroot; O=/run/ps5-official/root
[ -e "$D/STAGE_A_OK" ] || { echo "stage A not done"; exit 1; }
cleanup() { for m in dev tmp run sys proc etc usr; do umount -R -l "$R/$m" 2>/dev/null || true; done; }
case "${1:-}" in
prepare)
  mkdir -p "$R"/{usr,etc,var,proc,sys,dev,tmp,run}
  for l in bin lib lib64 sbin; do ln -sfn usr/$l "$R/$l"; done
  [ -d "$R/var/lib" ] || rsync -aHAX "$O/var/" "$R/var/"
  mountpoint -q "$R/usr" || mount --bind "$D/usr" "$R/usr"
  mountpoint -q "$R/etc" || mount --bind "$D/etc" "$R/etc"
  mountpoint -q "$R/proc" || mount -t proc proc "$R/proc"
  mountpoint -q "$R/sys" || mount -t sysfs -o ro sysfs "$R/sys"
  mountpoint -q "$R/dev" || { mount --rbind /dev "$R/dev"; mount --make-rslave "$R/dev"; }
  mountpoint -q "$R/tmp" || mount -t tmpfs tmpfs "$R/tmp"
  mountpoint -q "$R/run" || mount -t tmpfs tmpfs "$R/run"
  mkdir -p "$R/run/systemd/resolve" "$R/tmp/pkgs"
  cp /run/systemd/resolve/resolv.conf "$R/run/systemd/resolve/stub-resolv.conf"; cp /run/systemd/resolve/resolv.conf "$R/run/systemd/resolve/resolv.conf"
  cp /var/home/ps5/ps5-linux/kernel/770c0a6/linux-ps5-7.3.3-1.x86_64.rpm /var/home/ps5/ps5-linux/mesa/26.3.3-1.fc45/*.rpm "$R/tmp/pkgs/"
  echo prepared ;;
run) shift; chroot "$R" /bin/bash -c "$*" ;;
cleanup) cleanup; echo cleaned ;;
*) echo "usage"; exit 1 ;;
esac
