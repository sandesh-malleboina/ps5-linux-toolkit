#!/bin/bash
# root. Stage A: copy /usr and /etc of the official PS5 Bazzite image next to the live system and carry local state over.
# Nothing in the live /usr or /etc is changed.
set -euo pipefail
N=45.20261221; D=/ps5-deploy/$N; O=/run/ps5-official/root
mountpoint -q "$O" || { echo "official image not mounted"; exit 1; }
[ -e "$D/usr" ] || [ -e "$D/etc" ] && { echo "$D/usr or etc already exists"; exit 1; }
echo "[A1] copy usr ($(date +%T))"; rsync -aHAX --numeric-ids "$O/usr/" "$D/usr/"
echo "[A2] copy etc ($(date +%T))"; rsync -aHAX --numeric-ids "$O/etc/" "$D/etc/"
echo "[A3] kernel modules of the installed kernel build (the image has a different build of 7.3.3)"
rsync -aHAX --delete /usr/lib/modules/7.3.3/ "$D/usr/lib/modules/7.3.3/"
echo "[A4] Wi-Fi/Bluetooth firmware (staged from the boot partition on the live system)"
install -D -p -m644 /usr/lib/firmware/nxp/pcieuartiw620_combo_v1.bin "$D/usr/lib/firmware/nxp/pcieuartiw620_combo_v1.bin"
echo "[A5] carry local state into the new etc"
cd /etc
for f in machine-id shadow locale.conf vconsole.conf .linuxbrew sudoers.d/ps5-perf systemd/system/ps5-perf.service \
         systemd/system/multi-user.target.wants/ps5-perf.service tuned/active_profile tuned/bootcmdline tuned/ppd_base_profile \
         tuned/profile_mode modprobe.d/tuned.conf bazzite/flatpak_manager_image_name bazzite/flatpak_manager_version \
         cardwire/cardwire.toml localtime; do
  if [ -e "$f" ] || [ -L "$f" ]; then mkdir -p "$D/etc/$(dirname "$f")"; cp -a --remove-destination "$f" "$D/etc/$f"; echo "   carried $f"; else echo "   (absent on live: $f)"; fi
done
cp -a ssh/ssh_host_* "$D/etc/ssh/"; echo "   carried ssh host keys"
mkdir -p "$D/etc/NetworkManager/system-connections"; cp -a NetworkManager/system-connections/. "$D/etc/NetworkManager/system-connections/"; echo "   carried NetworkManager connections"
rm -f "$D/etc/systemd/system/multi-user.target.wants/grow-rootfs.service"; echo "   disabled grow-rootfs.service (first-boot only)"
grep -q '^\[etawen-ps5\]' "$D/etc/dnf/repos.override.d/99-config_manager.repo" || printf '[etawen-ps5]\nenabled=0\n' >> "$D/etc/dnf/repos.override.d/99-config_manager.repo"
echo "[A6] checks"
echo "   caps official/new: $(getcap -r "$O/usr" 2>/dev/null | wc -l) / $(getcap -r "$D/usr" 2>/dev/null | wc -l)"
echo "   setuid official/new: $(find "$O/usr" -xdev -perm -4000 | wc -l) / $(find "$D/usr" -xdev -perm -4000 | wc -l)"
echo "   files official/new: $(find "$O/usr" -xdev | wc -l) / $(find "$D/usr" -xdev | wc -l) (new includes the live module tree)"
ls "$D/usr/lib/firmware/amdgpu/" | grep -c cyan_skillfish2 | sed 's/^/   cyan_skillfish2 firmware files: /'
for f in "$D"/usr/lib/firmware/amdgpu/cyan_skillfish2*; do b=$(basename "$f"); cmp -s "$f" "/usr/lib/firmware/amdgpu/$b" && echo "   same as live: $b" || echo "   DIFFERS from live or missing on live: $b"; done
touch "$D/STAGE_A_OK"; echo "[A] done ($(date +%T))"
