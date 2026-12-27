#!/bin/bash
# Unit-test the REAL systemd-fstab-generator of this machine against a proposed
# kernel command line, without touching the system.
#
# The generator only writes unit files into the three directories given as
# arguments.  We run it with:
#   SYSTEMD_IN_INITRD=1|0      pretend to be inside / outside the initrd
#   SYSTEMD_PROC_CMDLINE=...   the command line under test
#   SYSTEMD_FSTAB=...          stands in for the initrd's own /etc/fstab
#   SYSTEMD_SYSROOT_FSTAB=...  stands in for /sysroot/etc/fstab
# (all four are honoured by systemd 262.1: src/basic/initrd-util.c:22,
#  src/basic/proc-cmdline.c:146+162, src/shared/fstab-util.c:448,
#  src/fstab-generator/fstab-generator.c:814)
#
# usage: run-fstab-generator-test.sh <name> <in_initrd 0|1> <sysroot-fstab-file|none> <cmdline...>
#
# Output goes to $OUT/<name>/  (default OUT = scratch dir), a listing of every
# generated file and symlink is printed and stored as $OUT/<name>/LISTING.txt
set -u
GEN=/usr/lib/systemd/system-generators/systemd-fstab-generator
OUT=${OUT:-/tmp/claude-1000/s/636070216090/scratchpad/wf1/bootmech/gen}
name=$1; initrd=$2; sysroot_fstab=$3; shift 3
cmdline="$*"

d="$OUT/$name"
rm -rf -- "$d"
mkdir -p "$d/normal" "$d/early" "$d/late"
: > "$d/empty-fstab"
if [ "$sysroot_fstab" = none ]; then
    sysroot_fstab="$d/does-not-exist-fstab"
fi
if [ "$initrd" = 1 ]; then
    fstab="$d/empty-fstab"            # the initrd's own /etc/fstab
else
    fstab="${HOST_FSTAB:-/etc/fstab}"  # host mode: the real fstab (read only)
fi

printf '%s\n' "$cmdline" > "$d/CMDLINE.txt"
{
  echo "### test:        $name"
  echo "### in_initrd:   $initrd"
  echo "### cmdline:     $cmdline"
  echo "### cmdline len: ${#cmdline}"
  echo "### SYSTEMD_FSTAB=$fstab"
  echo "### SYSTEMD_SYSROOT_FSTAB=$sysroot_fstab"
  echo "### generator:   $GEN ($(sha256sum < "$GEN" | cut -c1-16)...)"
  echo
  echo "----- generator stderr (debug log) -----"
  # env -i: clean environment, so that nothing (e.g. SYSTEMD_INVOKED_AS) leaks in
  env -i PATH=/usr/bin:/usr/sbin \
      SYSTEMD_IN_INITRD="$initrd" \
      SYSTEMD_PROC_CMDLINE="$cmdline" \
      SYSTEMD_FSTAB="$fstab" \
      SYSTEMD_SYSROOT_FSTAB="$sysroot_fstab" \
      SYSTEMD_LOG_LEVEL=debug SYSTEMD_LOG_TARGET=console SYSTEMD_LOG_COLOR=0 \
      timeout 20 "$GEN" "$d/normal" "$d/early" "$d/late" 2>&1
  echo "----- exit status: $? -----"
  echo
  echo "----- generated tree -----"
  (cd "$d" && find normal early late -mindepth 1 \( -type l -printf '%p -> %l\n' \) -o \( -type f -printf '%p (file, %s bytes)\n' \) -o \( -type d -printf '%p/\n' \) | LC_ALL=C sort)
  echo
  (cd "$d" && find normal early late -type f | LC_ALL=C sort | while read -r f; do
      echo "===== $f ====="
      cat "$f"
      echo
  done)
} > "$d/LISTING.txt" 2>&1
cat "$d/LISTING.txt"
