#!/usr/bin/env bash
# Update the PS5 Linux kernel (+ built-in Wi-Fi/Bluetooth/fan/HDMI drivers) from the official
# ps5-linux-patches GitHub releases. This is THE update path on this machine:
# Bazzite's own updater (bootc/rpm-ostree) is disabled on the flattened PS5 image and the
# image's built-in dnf repo (repo.etawen.dev) is dead.
#
#   ~/ps5-linux/update-ps5-kernel.sh           check, and install if a newer build exists
#   ~/ps5-linux/update-ps5-kernel.sh --check   only report
#
# The new kernel is used from the next boot (cold boot via the jailbreak, or ~/ps5-linux/warm-reboot.sh).
set -euo pipefail
P="$HOME/ps5-linux"; STATE="$P/kernel/INSTALLED"
sudo_() { sudo "$@"; }
J=$(curl -fsS -m 30 "https://api.github.com/repos/ps5-linux/ps5-linux-patches/releases?per_page=1")
read -r TAG URL SHA < <(python3 - "$J" <<'PY'
import sys, json, re
r = json.loads(sys.argv[1])[0]
a = next(x for x in r["assets"] if x["name"].endswith(".x86_64.rpm"))
m = re.search(r"([0-9a-f]{64})\s+" + re.escape(a["name"]), r.get("body") or "")
print(r["tag_name"], a["browser_download_url"], m.group(1) if m else "-")
PY
)
CUR=$(cat "$STATE" 2>/dev/null || echo unknown)
echo "installed: $CUR"; echo "latest   : $TAG"
[ "$CUR" = "$TAG" ] && { echo "Already up to date."; exit 0; }
[ "${1:-}" = "--check" ] && { echo "Update available."; exit 0; }
[ "$SHA" = "-" ] && { echo "No checksum published for this release; refusing to install." >&2; exit 1; }
D="$P/kernel/$TAG"; mkdir -p "$D"; F="$D/$(basename "$URL")"
curl -fSL -m 1800 -o "$F" "$URL"
echo "$SHA  $F" | sha256sum -c - || { echo "Checksum mismatch; not installing." >&2; exit 1; }
# Keep the kernel that is booting fine today as a fallback on the boot partition.
sudo_ cp /boot/efi/bzImage /boot/efi/bzImage.old
sudo_ cp /boot/efi/initrd.img /boot/efi/initrd.img.old
sudo_ rpm -Uvh --nosignature --replacefiles --replacepkgs --nodeps "$F"
sudo_ cmp /boot/efi/bzImage "/boot/vmlinuz-$(rpm -q --qf '%{version}' linux-ps5)" && echo "$TAG" > "$STATE"
sync
echo "Installed $TAG. It takes effect on the next boot. Until then newly plugged devices may not get a driver."
