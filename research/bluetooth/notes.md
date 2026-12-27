# Bluetooth investigation notes (run 2, started 2026-12-25 ~01:30 IST) — IN PROGRESS

Scratch (may vanish on reboot): /tmp/claude-1000/s/636070216090/scratchpad/wf1/bluetooth
Durable evidence copies: /var/home/ps5/ps5-linux/research/bluetooth/evidence/

## 1. Timeline of this boot (boot 0, kernel "#1 SMP PREEMPT_DYNAMIC Sat Nov 14 17:15:09 UTC 2026") — VERIFIED from logs
Source: scratch kern-b0-iso.log (wall clock) and evidence/boot0-userspace-and-kernel-380s-620s.log (seconds since boot).
- 22:24:54 boot. 22:25:03 btusb binds ("btusb 5-3:1.0: PS5 IW620: legacy LE, host address resolution; link key re-request").
- 22:27:41 BT keyboard "Kreo Swarm 5.0" connects (HID).
- t=397.9s (22:31:32) bluetoothd: "Unable to get Hands-Free Voice gateway SDP record: Host is down"; plasmashell "PendingCall Error: br-connection-page-timeout"  (= a connect attempt from the Plasma applet to a device that did not answer).
- t=424.8s (22:31:59) speaker "Xiaomi Sound Outdoor" connects (AVRCP input device; PipeWire nodes bluez_output.<mac>.1 AND bluez_input.<mac>.0 => it came up in the headset/hands-free (HFP, SCO voice link) profile, not only A2DP).
- t=492.24s (22:32:50.24) wireplumber: "Failure in Bluetooth audio transport", nodes bluez_input/bluez_output -> error.
- t=492.28s FIRST KERNEL BT ERROR: 19x "Bluetooth: hci0: corrupted SCO packet", then "SCO packet for unknown connection handle 8".
- t=492.3025s (22:32:50.306) "xhci_hcd 0000:40:00.6: Salina: event ring appears stuck after 33 TRBs".
- from t=492.3027s: "hci0: urb ... failed to resubmit (108)", "submission failed (108)", "sending frame failed (-108)"  (108 = ESHUTDOWN: the USB host controller no longer accepts transfers).
- t=507.5s "Opcode 0x200c failed: -108 / Unable to disable scanning / start background scanning failed".
- t=532–542s plasmashell "PendingCall Error: Did not receive a reply", "In Progress" x2 (applet connect/disconnect attempts failing).
- t=543.835s (22:33:41) bluetoothd "btd_adv_monitor_power_down", "Failed to set mode: Busy (0x0a)"; kernel "Opcode 0x0c1a failed: -108", "hci0: Error when powering off device on rfkill (-108)"  => an rfkill BLOCK was written at this moment.
- 22:34:53 first hung-task report: kworker/10:1 in btusb_work -> usb_kill_urb. 22:36:56: plasmashell thread "BluezQt::Rfkill" (tid 9485) in rfkill_fop_write -> rfkill_set_block -> hci_rfkill_set_block -> hci_dev_do_close -> btusb_flush -> usb_kill_urb; systemsettings (opened from the notification "bluedevil ConnectionFailed") blocked in rfkill_fop_open; cardwired blocked.
- rfkill0 (hci0) uevent says RFKILL_STATE=0 (soft-blocked) — read from uevent file by previous run (scratch rfkill-rfkill0-uevent.txt).

## 2. History across 19 boots (all on the same Nov 14 kernel build) — VERIFIED counts
(table produced by grep over scratch boots/k-N.log, a-N.log; see section to be filled)
- "event ring appears stuck": 1 of 19 boots (this one only). usb_kill_urb hang: 1 of 19. "corrupted SCO packet": 1 of 19. -108 errors: 1 of 19.

### History table (grep over boots/k-N.log + a-N.log; all 19 boots show uname "#1 SMP PREEMPT_DYNAMIC Sat Nov 14 17:15:09 UTC 2026")
- event-ring-stuck / usb_kill_urb hang / corrupted SCO / -108: ONLY boot 0 (1 of 19).
- Kernel hci0 lines in the 18 earlier boots: only "unexpected event for opcode 0x0000" (2 per boot, every boot, at btusb bind) and "Ignoring HCI_Connection_Complete for existing connection" (4 lines total). No btusb re-probe, no USB disconnect of usb 5-3 in any boot.
- BT devices seen (kernel input lines): Mouse "ArcticFox-BTM" (78 HID connects over 19 boots), Keyboard "Kreo Swarm 5.0" (2), "CMF Headphone Pro" (8 AVRCP), "Xiaomi Sound Outdoor" (9 AVRCP).
- bluetoothd messages, number of boots (of 19) in which each appears: "Unable to get io data for Hands-Free Voice gateway ... (107)" 7; "Unable to get Hands-Free Voice gateway SDP record: Host is down" 5; "avctp Control: Refusing unexpected connect" 5; "Failed to set mode: Busy (0x0a)" 3; "Failed to set mode: Failed (0x03)" 3; "Failed to add device <mac> (1): Failed (0x03)" 3; hog-lib "... unlikely error" 2; "policy.c reconnect_timeout Reconnecting services failed: Device or resource busy" 2; avdtp Suspend/Abort "Connection timed out (110)" 1.
- wireplumber/pipewire: "spa.bluez5.sink.media: Missing completion reports for packet ...: Bluetooth adapter firmware bug?" 3 boots; "bluez_output ... running -> error" 3 boots; "Failure in Bluetooth audio transport" 3 boots; "failed to switch codec" 1 boot.

## 4. Code: OLD (b33e7c5, running) vs NEW (770c0a6, installed) — VERIFIED by reading both patches
- OLD drivers/usb/host/xhci-ring.c hunk (evidence/OLD-b33e7c5-xhci-ring.c.patch): in xhci_handle_events(), for the Salina controller, after more than 32 events in one pass it prints "Salina: event ring appears stuck after %d TRBs", then sets `xhci->xhc_state |= XHCI_STATE_DYING` and returns -EIO. It does NOT call xhci_hc_died(), so pending URBs are never handed back.
  Consequence (upstream code read from scratch ksrc/): xhci_urb_enqueue returns -ESHUTDOWN (=108) when DYING (xhci.c:1674-1677)  => all the "(108)" errors. xhci_urb_dequeue, when DYING, only calls xhci_hc_died() and returns (xhci.c:1790-1795); xhci_hc_died() returns immediately if DYING is already set (xhci-ring.c:1394-1395) => the URB being cancelled is never given back => usb_kill_urb() waits forever. Log confirms: the line "xHCI host controller not responding, assume dead" (printed by a real xhci_hc_died) never appears in this boot.
- NEW hunk (evidence/NEW-770c0a6-xhci-ring.c.patch): the "stuck" check is gone; the loop simply stops after one full event ring (num_segs*TRBS_PER_SEGMENT events) and leaves the rest to the next poll. No DYING marking.
- This fix came in commit 1472828 (2026-11-14 15:36 -0700, "ps5: fix hangs, panics and error paths (#83)"), whose message says: "the salina xhci handler marked the host dying after 32 events in one pass, so a normal burst stopped every device on 40:00.6 until reboot. stop the pass after one full event ring and leave the rest to the next poll."
- Poller (xhci-ps5.c, same in old and new apart from a printk->pr_debug): SALINA_POLL_INTERVAL_MS = 1; a delayed work on the system workqueue re-arms itself every msecs_to_jiffies(1); each run does spin_trylock on xhci->lock (if busy: skips this round), checks the status register, and if an event is pending calls xhci_handle_events(). There is no hardware interrupt for this controller.
- btusb.c: OLD patch 284 lines, NEW 1298 lines. Additions in NEW are PS5 Pro MT7925 support and rest-mode (S3) wake/host-sleep handling for the IW620 (port power-off on system sleep, reset_resume). The IW620 run-time quirks are identical in both (BTUSB_MARVELL, IFNUM_0, BROKEN_LE_DEFAULT_PHY, NO_AUTOSUSPEND, legacy LE, link-key re-request). hci_sync.c / hci.h / hidp/core.c / xhci.c / xhci.h hunks are byte-identical old vs new.
  => NEW contains NO change aimed at audio choppiness or radio coexistence.
