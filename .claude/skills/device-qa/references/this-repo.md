# This repository: the elevator controller on Raspberry Pi (elevator-rpi)

Reads RFID tags in the shaft, knows the floor, decides whether the elevator runs its Shabbat program, and reports to the
cloud. **This repository is public.** Never write here, or in a commit or PR, a site or customer name, an address, a device
or elevator identity, a tag number or a key. Reports with such details stay outside git.

What reaches devices: controllers pull `main`. A push of `VERSION` to `main` offers the update to all. A branch of its own
does nothing. `CLAUDE.md` holds the history of each fault below; the version numbers point to it.

## Where things are

Project in `~/elevator-RFID` or `~/elevator-rpi`; `rfid_config.json` (secret, never in git); `logs/rfid_tracker.log` and
`logs/shabbat_detector.log`, turned over weekly, four weeks kept; state in `/var/lib/shabbat_detector`. Services:
`rfid-tracker`, `shabbat-detector`, `fleet-agent`, `elevator-config-web` (a local page on port 8080 of the device).

## Collect

```bash
H=USER@ADDRESS; OUT=$(mktemp -d)/device-qa; mkdir -p "$OUT"; D=.claude/skills/device-qa/scripts
for s in collect_rpi collect_elevator; do tr -d '\r' < $D/$s.sh | ssh -o BatchMode=yes $H 'bash -s' > "$OUT/$s-1.txt" 2>&1; done
```

`monitor.py` in the project folder shows the live state, reading only. An elevator controller in a building is a working
device: reading only, unless he names it and says yes. Never stop `rfid-tracker` or `shabbat-detector` near or during Shabbat
or a holiday: a stopped detector leaves the elevator in its last mode.

There is **no** ready test here that drops the Wi-Fi. Do not improvise one on a device whose only door is Wi-Fi.

## Known faults

All were seen on real devices and fixed in the version given. Back again = older version, or the fix broke.

| Id | Symptom | Prove | Clear |
|---|---|---|---|
| E1 | After a power cut a service is "enabled" and dead, without one log line | `collect_elevator`: NEVER started; journal "ordering cycle" (1.0.11). `After=multi-user.target` together with `WantedBy=multi-user.target` | start times after two restarts |
| E2 | Service stays "activating", folder belongs to root | `User=root` in the unit after a remote update (1.1.3, 1.1.4) | owner and User are the ordinary user |
| E3 | Update fails: "Permission denied" in `.git` | `.git` belongs to root after `sudo git pull` | owner |
| E4 | Detector crashes in a loop, elevator stuck in its last mode | `'list' object has no attribute 'items'`: the cloud returned a table of floors 0..N as a list (1.1.5) | no Traceback, restarts=0 |
| E5 | No floors after start, later fine | serial adapter came late or got another number | port exists, by-id |
| E6 | No floors at all | reader, supply, cable, antenna: from the wire up, `esp.md` "Sensors and wires" holds here too | raw bytes arrive |
| E7 | Floors jump between two neighbours, log grows by tens of MB | two tags seen together: distance, antenna power `RF_POWER` (1.0.11 limits the log only) | one tag per stop |
| E8 | Logs do not reach the backup | file over 100 MB, or "non-fast-forward" (1.0.10, 1.0.11) | last backup date |
| E9 | Does not enter Shabbat mode | time window from hebcal, stops not as the settings say, cycle counted wrong (1.0.10). Replay the log | replay enters |
| E10 | Does not leave Shabbat mode | every floor listed as a stop, so nothing counts as an exception (1.1.7, 1.1.8) | replay leaves |
| E11 | Second day of a holiday, or two-day holiday | calendar and place (1.1.12) | `tests/test_hebcal_gate.py` |
| E12 | A setting from the dashboard is ignored | a write of a single field was dropped (1.0.10) | change arrives in the detector log |
| E13 | Data use climbs | reconnect loop without a growing wait (1.1.11) | `tests/test_firebase_backoff.py` |
| E14 | Floor 0 vanishes | zero treated as empty (1.0.10) | |
| E15 | Hot, slow | `temp_c`, `collect_rpi` heat | under 65 |
| E16 | Journal empty after a restart | `REDUCE_SD_WEAR` keeps it in memory on purpose; `logs/` stays | |

**A decision about Shabbat mode is judged by replay, not by waiting a week.** `tools/replay_detection.py` runs a recorded
`rfid_tracker.log` through the real detector and prints when it would have entered and left; `--legacy` compares with the
behaviour before 1.1.7. Read the usage at its top. The export and the log it needs are private: keep them outside git.

## Tests without a device

```bash
python3 -m pytest tests -q          # 143 passed in December 2026, about a minute
bash -n setup.sh && bash -n .claude/skills/device-qa/scripts/*.sh
```

## Reviewing a change here

On top of `review.md`: units come from `systemd/*.service.in`, not from the old copies; settings exist in the device file and
in the cloud (who wins?); every table with floors as keys must survive arriving as a list; `SHABBAT_OVERRIDE` always wins;
failure of the calendar service may prevent an exit, never cause one.
