# PS5 Linux toolkit

Scripts and notes for running a jailbroken PlayStation 5 as a Linux desktop (the [ps5-linux](https://github.com/ps5-linux) project, Bazzite image copied flat onto a USB SSD).

> Addresses, serial numbers, passwords and keys were replaced with placeholders (for example `192.168.0.10`, `QUEST_SERIAL`, `AA:BB:CC:DD:EE:FF`). Put in your own before running anything.

| Folder | What is in it |
|---|---|
| `kernel/` | `update-ps5-kernel.sh` fetches the newest PS5 kernel from the project's releases, checks its checksum and keeps the previous one; `rollback-kernel.sh` puts the old one back; `warm-reboot.sh` restarts Linux straight into the kernel on the boot partition (kexec), with no trip through the PlayStation menu. |
| `bin/` | `ps5-perf` and its service (processor at full clock at start; `vr-on` / `vr-off` for the graphics clock and fan curve), `ps5-healthcheck` (kernel, drivers, Vulkan, Bluetooth after a restart), `input-timing-*` (measures stalls of a mouse or keyboard receiver, timing only), `game-wrap` (performance mode while a game runs), `vkey`, `shot`, `ts-lines`. |
| `bazzite-update/` | A way to move the flat system to a newer Bazzite without reflashing: the new system tree sits in its own folder and two kernel options select it. Built and checked, not yet booted. |
| `vr/` | Quest 3 PC-VR over USB with WiVRn and H.264 (ALVR and Steam Link did not work on this graphics stack): start/stop scripts, a one-click Half-Life: Alyx launcher that waits for the headset, `vr-set` to change headset app settings, and a measuring kit (`vrbench-*`, `hla-con`) because WiVRn has no frame-rate display. |
| `gamebench/` | Unattended game benchmark for Assassin's Creed Black Flag: starts the game, walks the menus, runs the built-in benchmark, takes a screenshot, closes the game. |
| `bluetooth/` | The PS5 has one radio for Wi-Fi and Bluetooth. `bt-short-packets` keeps audio packets short so a Bluetooth speaker does not stutter while a Bluetooth mouse moves; `measure/` holds the tools used to find that. |
| `research/` | Notes: the Bluetooth freeze on the older kernel, VR measurements, update tooling, and test scripts for the boot mechanism. |

## Results worth knowing

- A blind `dnf upgrade` on this image replaces the graphics drivers with a build that has no hardware video encoding, which breaks VR. Update the kernel and Mesa only through the scripts here.
- Half-Life: Alyx on a Quest 3: locked 72 frames per second at fidelity level 3 with the headset set to 72 Hz. At 90 Hz the same scene alternated around 60.
- Assassin's Creed Black Flag at 1440p: Medium with FSR Performance and FSR frame generation gave 115 shown and 56 real frames per second.
