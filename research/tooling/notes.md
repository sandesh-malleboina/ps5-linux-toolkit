# tooling notes (update channels on the PS5 Bazzite box) - WORK IN PROGRESS

Written by the "tooling" research agent on 2026-12-24 (IST). This file is rewritten at the end
with the full findings; if you see this header the agent was interrupted.

## Hazard found while working (valid for the wedged boot of 2026-12-24 22:24 only)

- `cat /proc/misc` BLOCKS FOREVER (state D) on the wedged boot, exactly like opening a misc
  device: reading /proc/misc takes the same `misc_mtx`. I ran it once at ~23:40 and left an
  unkillable `cat /proc/misc` (PID 46929) behind until the next reboot. It holds nothing and
  uses no CPU, it only adds 1 to the load average.
- Other sessions left `cat /sys/class/rfkill/rfkill0/soft`, `rfkill list`, `vulkaninfo` and
  ~35 `/usr/bin/cardwired` processes in the same state (seen in `ps`).
- So on a wedged boot avoid: any misc device, /proc/misc, /sys/class/rfkill/*,
  and every tool that uses libdevmapper (it reads /proc/misc): dmsetup, lvm, cryptsetup, kpartx.
