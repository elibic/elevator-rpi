# Raspberry Pi

Collect with `scripts/collect_rpi.sh` (see `real-device.md`). It only reads. Then go bottom up.

| Layer | Look at | Bad sign | Clean sign |
|---|---|---|---|
| Power | `vcgencmd get_throttled`, kernel lines "Undervoltage" | bit 0 (now) or bit 16 (since boot): weak supply, thin cable, too many USB parts | `0x0` after the fault happened, without a restart in between |
| Heat | `vcgencmd measure_temp` | 80 and up slows down, 85 slows hard | under 65 |
| Card | kernel lines `mmc`, `I/O error`, `EXT4-fs error`, `FAT-fs ... not properly unmounted`; a root that turned read-only by itself | any I/O error | none since boot, and none in the last kept log |
| Before Linux | rainbow square that stays, green lamp pattern, dark with red lamp | stopped before the system: card, boot files or supply. No remote check can reach it | - |
| Boot | `systemctl --failed`; journal "ordering cycle", "Dependency failed" | a job deleted to break a cycle: the service is enabled, dead, and has no log line | all wanted services started, with start times |
| Memory | `free`, `swapon`, journal "Out of memory", "oom-kill" | no swap at all on a small board with a browser | swap present, no kills |
| Clock | `timedatectl`, first journal lines | date jumps by hours or days right after boot: timers fire at the wrong time | synchronized, no jump |
| Wi-Fi | see below | | |
| Program | `systemctl show -p NRestarts,ActiveState,SubState,ActiveEnterTimestamp` | counter climbs; "activating" that never ends | counter 0, useful lines recent |

Bits of `get_throttled`: 0 low voltage now, 1 slowed now, 2 throttled now, 3 heat limit now; 16 to 19 the same since boot.
A restart clears them, so read them **before** restarting.

## Wi-Fi, in order

1. Is the radio there and allowed? `rfkill list`, `iw reg get`. Country `00` hides some channels.
2. Joined to what? `iw dev wlan0 link`, `nmcli -t dev status`. Signal: above -60 good, -67 usable, under -75 drops.
3. 2.4 or 5 GHz, and does the router move devices between them under one name?
4. `iw dev wlan0 get power_save`. "on" is a known source of delays and drops on the small boards. Proof needs a comparison
   on the same device and place, because drops are also reported with it off.
5. Address, router, DNS, outside, each one alone: `ip -4 addr`, ping the router, `getent hosts`, an https request.
6. What did it say when it left? Journal of `NetworkManager` and `wpa_supplicant`, kernel lines `brcmfmac`. Reason codes:
   `locally_generated=1` the device left; otherwise the router threw it out. `4WAY_HANDSHAKE` failures mean a wrong password.
7. How many networks are saved? Each dead one costs a try before the right one.
8. One radio cannot do everything: being its own hotspot, scanning and staying joined disturb each other.
9. Who scans? Any program that lists networks can make the radio leave the channel for a moment.

## Read-only root (locked card)

`findmnt /` says overlay, or `overlayroot=tmpfs` / `boot=overlay` in `/proc/cmdline`. Then everything written outside the
boot partition is in memory and **is gone at the next restart**: logs, saved networks, settings, updates. Ask of every
"it forgot": was the card locked when it was saved?

## After a power cut or update

Compare before and after: version, services, network joined by itself, address, clock, root state, the program's own state
file. An update that "succeeded" is proven only by the new version still running after another restart.
