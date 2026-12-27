#!/bin/bash
# Static check of the DEPLOYED initrd's unit graph with the units that the real
# fstab-generator produced for a given command line (see run-fstab-generator-test.sh).
#
# What it does: takes the unit files extracted from /boot/efi/initrd.img
# (lsinitrd --unpack, as an ordinary user, into $ROOT), hard-link-copies them,
# drops the generated units into etc/systemd/system of the copy, and asks
# "systemd-analyze verify --root=<copy> initrd.target ..." to build the start
# transaction.  systemd-analyze runs a *test-mode* manager
# (MANAGER_TEST_RUN_MINIMAL, src/analyze/analyze-verify-util.c:289-294): nothing is
# started, no generators are run, no cgroups/devices are touched.  It reports
# ordering cycles ("Found ordering cycle") and unloadable units.
#
# usage: verify-initrd-graph.sh <gen-test-name> [extra unit names to dump...]
set -u
S=/tmp/claude-1000/s/636070216090/scratchpad/wf1/bootmech
ROOT=$S/initrd/root            # extracted initrd (units, generators, scripts)
GEN=${GEN:-$S/gen}             # output of run-fstab-generator-test.sh
name=$1; shift
V=$S/verify/$name
rm -rf -- "$V"; mkdir -p "$S/verify" "$S/empty-env-generators"
cp -al "$ROOT" "$V"
mkdir -p "$V/etc/systemd/system"
# generated units (files, drop-in dirs and .wants/.requires symlinks)
cp -a "$GEN/$name/normal/." "$V/etc/systemd/system/"
# what dracut-rootfs-generator adds in the real initrd for root=LABEL=bazzite
mkdir -p "$V/etc/systemd/system/initrd.target.wants"
ln -sf '../dev-disk-by\x2dlabel-bazzite.device' "$V/etc/systemd/system/initrd.target.wants/dev-disk-by\\x2dlabel-bazzite.device"

cmdline=$(cat "$GEN/$name/CMDLINE.txt")
echo "### verify: $name"
echo "### cmdline: $cmdline"
env -i PATH=/usr/bin:/usr/sbin \
    SYSTEMD_IN_INITRD=1 \
    SYSTEMD_PROC_CMDLINE="$cmdline" \
    SYSTEMD_ENVIRONMENT_GENERATOR_PATH="$S/empty-env-generators" \
    SYSTEMD_LOG_LEVEL="${LOGLEVEL:-info}" SYSTEMD_LOG_TARGET=console SYSTEMD_LOG_COLOR=0 SYSTEMD_PAGER=cat \
    timeout 60 systemd-analyze verify --root="$V" --man=no --recursive-errors=yes initrd.target initrd-switch-root.target "$@" 2>&1
echo "### systemd-analyze exit status: $?"
